require("dotenv").config();

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const cors = require("cors");
const express = require("express");
const jwt = require("jsonwebtoken");
const multer = require("multer");
const mongoose = require("mongoose");
const Career = require("./models/Career");
const Event = require("./models/Event");
const Post = require("./models/Post");
const Notification = require("./models/Notification");
const Conversation = require("./models/Conversation");
const Message = require("./models/Message");
const PushToken = require("./models/PushToken");
const { sendMessagePush, isPushConfigured } = require("./services/messagePush");
const Project = require("./models/Project");
const User = require("./models/User");
const Report = require("./models/Report");
const { setFollowRelationship } = require("./services/follow");
const { getLanguages: getTioLanguages, runCode: runTioCode } = require("./tioRunner");

const app = express();
const firebaseProjectId = process.env.FIREBASE_PROJECT_ID || "kariyer-app-d5a6f";
const uploadsDirectory = path.join(__dirname, "uploads");
const postImagesDirectory = path.join(uploadsDirectory, "posts");
fs.mkdirSync(postImagesDirectory, { recursive: true });

const acceptedImageTypes = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
  "image/gif": "gif",
};
const acceptedDocumentTypes = {
  "application/pdf": "pdf",
  "application/msword": "doc",
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document": "docx",
  "text/plain": "txt",
  "text/csv": "csv",
};
const acceptedDocumentExtensions = new Set(["pdf", "doc", "docx", "txt", "csv"]);
const postUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024, files: 10 },
  fileFilter: (_req, file, callback) => {
    const isAllowed = ["image", "images"].includes(file.fieldname)
      ? Boolean(acceptedImageTypes[file.mimetype])
      : file.fieldname === "attachments" &&
        (Boolean(acceptedDocumentTypes[file.mimetype]) ||
          acceptedDocumentExtensions.has(path.extname(file.originalname).slice(1).toLowerCase()));
    if (!isAllowed) {
      return callback(new Error("Fotoğraf için JPG, PNG, WEBP veya GIF; belge için PDF, DOC, DOCX, TXT ya da CSV seç."));
    }
    return callback(null, true);
  },
});

app.use(cors());
app.use(express.json({ limit: "64kb" }));
app.use("/uploads", express.static(uploadsDirectory));
app.set("trust proxy", 1);

let postUploadBucket;
let chatUploadBucket;
const chatUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024, files: 1 },
  fileFilter: (_req, file, cb) => {
    const mime = file.mimetype.split(";")[0].toLowerCase();
    if (!["image/jpeg", "image/png", "image/webp", "image/gif",
      "audio/mp4", "audio/m4a", "audio/x-m4a", "audio/aac", "audio/mpeg",
      "audio/webm", "audio/ogg", "audio/wav", "audio/x-wav", "video/webm"].includes(mime))
      return cb(new Error("Bu dosya türü desteklenmiyor."));
    return cb(null, true);
  },
});

function storeChatMedia(file) {
  return new Promise((resolve, reject) => {
    const stream = chatUploadBucket.openUploadStream(crypto.randomUUID(), {
      metadata: { contentType: file.mimetype },
    });
    stream.once("error", reject);
    stream.once("finish", () => resolve(stream.id));
    stream.end(file.buffer);
  });
}

app.get("/api/conversations/:id/messages/:messageId/media", requireFirebaseUser, async (req, res, next) => {
  try {
    const { id, messageId } = req.params;
    if (!mongoose.isValidObjectId(id) || !mongoose.isValidObjectId(messageId))
      return res.status(404).end();
    const conversation = await Conversation.findOne({ _id: id, participants: req.karinaUser._id }).select("_id");
    if (!conversation) return res.status(404).end();
    const message = await Message.findOne({ _id: messageId, conversation: id,
      hiddenFor: { $ne: req.karinaUser._id }, deletedAt: null });
    if (!message?.media?.fileId) return res.status(404).end();
    res.set("Content-Type", message.media.contentType || "application/octet-stream");
    res.set("Cache-Control", "private, no-store");
    res.set("X-Content-Type-Options", "nosniff");
    const stream = chatUploadBucket.openDownloadStream(message.media.fileId);
    stream.once("error", next);
    return stream.pipe(res);
  } catch (error) { return next(error); }
});

function storePostUpload(file) {
  if (!postUploadBucket) {
    throw new Error("Dosya deposu henüz hazır değil.");
  }
  const originalExtension = path.extname(file.originalname).slice(1).toLowerCase();
  const extension = file.fieldname === "image"
    ? acceptedImageTypes[file.mimetype]
    : acceptedDocumentTypes[file.mimetype] || originalExtension;
  const upload = postUploadBucket.openUploadStream(
    `${crypto.randomUUID()}.${extension}`,
    {
      metadata: {
        originalName: path.basename(file.originalname),
        contentType: file.mimetype,
      },
    },
  );
  return new Promise((resolve, reject) => {
    upload.once("error", reject);
    upload.once("finish", () => resolve(upload.id.toString()));
    upload.end(file.buffer);
  });
}

app.get("/api/uploads/:fileId", async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.fileId)) {
    return res.status(404).json({ message: "Dosya bulunamadı." });
  }
  try {
    const fileId = new mongoose.Types.ObjectId(req.params.fileId);
    const [file] = await postUploadBucket.find({ _id: fileId }).limit(1).toArray();
    if (!file) return res.status(404).json({ message: "Dosya bulunamadı." });
    res.set("Content-Type", file.metadata?.contentType || "application/octet-stream");
    res.set("Content-Length", String(file.length));
    res.set("X-Content-Type-Options", "nosniff");
    res.set("Cache-Control", "public, max-age=3600");
    const stream = postUploadBucket.openDownloadStream(fileId);
    stream.once("error", next);
    return stream.pipe(res);
  } catch (error) {
    return next(error);
  }
});

let firebaseSigningKeys = [];
let firebaseSigningKeysExpireAt = 0;

async function loadFirebaseSigningKeys() {
  if (Date.now() < firebaseSigningKeysExpireAt && firebaseSigningKeys.length) {
    return firebaseSigningKeys;
  }

  const response = await fetch(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  );
  if (!response.ok) throw new Error("Firebase imza anahtarları alınamadı.");
  const payload = await response.json();
  firebaseSigningKeys = payload.keys || [];
  const cacheControl = response.headers.get("cache-control") || "";
  const maxAge = Number(cacheControl.match(/max-age=(\d+)/)?.[1] || 3600);
  firebaseSigningKeysExpireAt = Date.now() + maxAge * 1000;
  return firebaseSigningKeys;
}

function getFirebaseSigningKey(header, callback) {
  loadFirebaseSigningKeys()
    .then((keys) => {
      const jwk = keys.find((key) => key.kid === header.kid);
      if (!jwk) throw new Error("Firebase imza anahtarı bulunamadı.");
      callback(null, crypto.createPublicKey({ key: jwk, format: "jwk" }));
    })
    .catch(callback);
}

function requireFirebaseUser(req, res, next) {
  const token = req.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return res.status(401).json({ message: "Devam etmek için hesabınla giriş yap." });
  }

  jwt.verify(
    token,
    getFirebaseSigningKey,
    {
      algorithms: ["RS256"],
      audience: firebaseProjectId,
      issuer: `https://securetoken.google.com/${firebaseProjectId}`,
    },
    async (error, claims) => {
      if (error || !claims || typeof claims.sub !== "string") {
        return res.status(401).json({ message: "Oturum doğrulanamadı. Yeniden giriş yap." });
      }

      try {
        let user = await User.findOne({ firebaseUid: claims.sub }).select("+avatarUploadId");
        if (!user) {
          const emailPart = String(claims.email || "buildlab")
            .split("@")[0]
            .toLowerCase()
            .replace(/[^a-z0-9_]/g, "")
            .slice(0, 18) || "buildlab";
          user = await User.create({
            firebaseUid: claims.sub,
            email: `firebase-${claims.sub}@users.buildlab.invalid`,
            username: `${emailPart}_${claims.sub.slice(-6)}`,
            fullName: claims.name || claims.email || "Karina kullanıcısı",
            avatarUrl: claims.picture || "",
            password: crypto.randomBytes(32).toString("hex"),
          });
        } else if (claims.picture && !user.avatarUrl && !user.avatarCustomized) {
          user.avatarUrl = claims.picture;
          await user.save();
        }

        req.karinaUser = user;
        req.firebaseClaims = claims;
        return next();
      } catch (dbError) {
        return next(dbError);
      }
    },
  );
}

function optionalFirebaseUser(req, res, next) {
  return req.get("authorization") ? requireFirebaseUser(req, res, next) : next();
}

async function blockedBetween(first, second) {
  return Boolean(await User.exists({ $or: [
    { _id: first, blockedUsers: second }, { _id: second, blockedUsers: first },
  ] }));
}

async function hiddenUsers(user) {
  if (!user) return [];
  const reverse = await User.find({ blockedUsers: user._id }).select("_id").lean();
  return [...(user.blockedUsers || []), ...reverse.map(p => p._id)];
}

function visiblePosts(user) {
  const publicPosts = { $or: [{ visibility: "public" }, { visibility: { $exists: false } }] };
  const audience = [publicPosts];
  if (user) {
    audience.push({ author: user._id });
    audience.push({ visibility: "followers", author: { $in: user.following || [] } });
  }
  return { status: { $ne: "draft" }, $or: audience };
}

async function accessiblePost(id, user) {
  if (!mongoose.isValidObjectId(id)) return null;
  return Post.findOne({ _id: id, ...visiblePosts(user), author: { $nin: await hiddenUsers(user) } });
}

function postOptions(body) {
  const parse = (value) => {
    try { return typeof value === "string" ? JSON.parse(value) : value; } catch { return []; }
  };
  const tags = parse(body.tags);
  const taggedUsers = parse(body.taggedUsers);
  return {
    tags: Array.isArray(tags) ? tags.map(String).map(t => t.replace(/^#/, "").trim().slice(0, 40)).filter(Boolean).slice(0, 8) : [],
    taggedUsers: Array.isArray(taggedUsers) ? taggedUsers.filter(mongoose.isValidObjectId).slice(0, 10) : [],
    location: typeof body.location === "string" ? body.location.trim().slice(0, 100) : "",
    visibility: ["public", "followers", "private"].includes(body.visibility) ? body.visibility : "public",
    commentsEnabled: body.commentsEnabled !== "false" && body.commentsEnabled !== false,
    status: body.status === "draft" ? "draft" : "published",
  };
}

function contentTags(content, tags) {
  const written = [...content.matchAll(/#([\p{L}\p{N}_]+)/gu)].map(match => match[1]);
  return [...new Set([...tags, ...written])].slice(0, 8);
}

app.get("/api/health", (_req, res) => {
  const connected = mongoose.connection.readyState === 1;
  res.status(connected ? 200 : 503).json({
    status: connected ? "healthy" : "unavailable",
    database: connected ? "connected" : "disconnected",
    pushConfigured: isPushConfigured(),
    timestamp: new Date().toISOString(),
  });
});

app.get("/api/careers", async (_req, res, next) => {
  try {
    const careers = await Career.find()
      .select("-applicants")
      .sort({ title: 1 })
      .lean();
    res.json(careers);
  } catch (error) {
    next(error);
  }
});

app.get("/api/careers/:idOrSlug", async (req, res, next) => {
  try {
    const { idOrSlug } = req.params;
    const query = mongoose.isValidObjectId(idOrSlug)
      ? { _id: idOrSlug }
      : { slug: idOrSlug.toLowerCase() };
    const career = await Career.findOne(query).select("-applicants").lean();
    if (!career) {
      return res.status(404).json({ message: "Kariyer bulunamadı." });
    }

    const events = await Event.find({ careerId: career._id })
      .sort({ startDate: 1 })
      .populate("careerId", "title slug")
      .lean();
    return res.json({ career, events });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/events", async (_req, res, next) => {
  try {
    const events = await Event.find()
      .sort({ startDate: 1 })
      .populate("careerId", "title slug")
      .lean();
    res.json(events);
  } catch (error) {
    next(error);
  }
});

app.delete("/api/projects/:id", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Proje bulunamadı." });
    const project = await Project.findOneAndDelete({ _id: req.params.id, owner: req.karinaUser._id });
    if (!project) return res.status(404).json({ message: "Proje bulunamadı veya silme yetkin yok." });
    return res.json({ deleted: true });
  } catch (error) { return next(error); }
});

app.get("/api/projects/:id/detail", optionalFirebaseUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Proje bulunamadı." });
  try {
    const project = await Project.findById(req.params.id)
      .populate("owner", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username avatarUrl").lean();
    if (!project) return res.status(404).json({ message: "Proje bulunamadı." });
    return res.json({ ...project, isOwner: Boolean(req.karinaUser && project.owner?._id?.equals(req.karinaUser._id)) });
  } catch (error) { return next(error); }
});
app.post("/api/projects/:id/like", requireFirebaseUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Proje bulunamadı." });
  try {
    const id = req.karinaUser._id;
    const project = await Project.findOneAndUpdate(
      { _id: req.params.id }, [{ $set: { likes: { $cond: [
        { $in: [id, { $ifNull: ["$likes", []] }] },
        { $setDifference: ["$likes", [id]] },
        { $setUnion: [{ $ifNull: ["$likes", []] }, [id]] },
      ] } } }], { new: true },
    ).select("likes");
    if (!project) return res.status(404).json({ message: "Proje bulunamadı." });
    return res.json({ liked: project.likes.some(v => v.equals(id)), likesCount: project.likes.length });
  } catch (error) { return next(error); }
});
app.post("/api/projects/:id/comments", requireFirebaseUser, async (req, res, next) => {
  const text = typeof req.body?.text === "string" ? req.body.text.trim() : "";
  if (!mongoose.isValidObjectId(req.params.id) || !text || text.length > 2000)
    return res.status(400).json({ message: "Geçerli bir yorum gir." });
  try {
    const project = await Project.findByIdAndUpdate(req.params.id,
      { $push: { comments: { user: req.karinaUser._id, text, createdAt: new Date() } } }, { new: true })
      .populate("comments.user", "fullName username avatarUrl");
    if (!project) return res.status(404).json({ message: "Proje bulunamadı." });
    return res.json(project.comments[project.comments.length - 1]);
  } catch (error) { return next(error); }
});

app.get("/api/projects", optionalFirebaseUser, async (req, res, next) => {
  try {
    const query = { owner: { $nin: await hiddenUsers(req.karinaUser) } };
    if (["project", "lab"].includes(req.query.type)) query.type = req.query.type;
    if (typeof req.query.tech === "string" && req.query.tech.trim()) {
      query.techStack = { $regex: escapeRegex(req.query.tech.trim()), $options: "i" };
    }
    const projects = await Project.find(query)
      .select("-tasks")
      .sort({ createdAt: -1 })
      .populate("owner", "fullName username role avatarUrl")
      .populate("collaborators", "fullName username role avatarUrl")
      .lean();
    res.json(projects);
  } catch (error) {
    next(error);
  }
});

app.post("/api/projects", requireFirebaseUser, async (req, res, next) => {
  try {
    const title = typeof req.body.title === "string" ? req.body.title.trim() : "";
    const description = typeof req.body.description === "string"
      ? req.body.description.trim()
      : "";
    if (!title || !description) {
      return res.status(400).json({ message: "Proje adı ve açıklaması gerekli." });
    }

    const techStack = Array.isArray(req.body.techStack)
      ? req.body.techStack.map(String).map((item) => item.trim()).filter(Boolean).slice(0, 12)
      : [];
    const linkFields = ["repoUrl", "liveUrl"];
    const links = {};
    for (const field of linkFields) {
      const value = typeof req.body[field] === "string" ? req.body[field].trim() : "";
      if (!value) {
        links[field] = "";
        continue;
      }
      try {
        const parsed = new URL(value);
        if (!["http:", "https:"].includes(parsed.protocol)) throw new Error("Invalid protocol");
        links[field] = parsed.toString().slice(0, 500);
      } catch {
        return res.status(400).json({ message: "GitHub ve canlı proje bağlantılarını https:// ile başlayan tam bağlantı olarak yaz." });
      }
    }
    const project = await Project.create({
      owner: req.karinaUser._id,
      title: title.slice(0, 100),
      description: description.slice(0, 2000),
      techStack,
      ...links,
      type: "project",
    });
    const savedProject = await Project.findById(project._id)
      .populate("owner", "fullName username role avatarUrl")
      .lean();
    return res.status(201).json(savedProject);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/posts", optionalFirebaseUser, async (req, res, next) => {
  try {
    const query = { ...visiblePosts(req.karinaUser), author: { $nin: await hiddenUsers(req.karinaUser) } };
    if (typeof req.query.tag === "string" && req.query.tag.trim()) {
      query.tags = { $regex: escapeRegex(req.query.tag.trim()), $options: "i" };
    }
    const posts = await Post.find(query)
      .sort({ createdAt: -1 })
      .populate("author", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username")
      .lean();
    res.json(posts.map(post => ({ ...post, isOwner: Boolean(req.karinaUser && post.author?._id?.equals(req.karinaUser._id)), isLiked: Boolean(req.karinaUser &&
      (post.likes || []).some(id => id.equals(req.karinaUser._id))) })));
  } catch (error) {
    next(error);
  }
});

app.get("/api/users/me/posts", requireFirebaseUser, async (req, res, next) => {
  try {
    const posts = await Post.find({ author: req.karinaUser._id })
      .sort({ createdAt: -1 })
      .populate("author", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username")
      .lean();
    return res.json(posts.map((post) => ({
      ...post, isOwner: true,
      isLiked: (post.likes || []).some((userId) => userId.equals(req.karinaUser._id)),
    })));
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/notifications/read", requireFirebaseUser, async (req, res, next) => {
  try {
    await Notification.updateMany({ recipient: req.karinaUser._id, readAt: null }, { $set: { readAt: new Date() } });
    return res.json({ updated: true });
  } catch (error) { return next(error); }
});
app.post("/api/push-tokens", requireFirebaseUser, async (req, res, next) => {
  try {
    const token = typeof req.body.token === 'string' ? req.body.token : '';
    if (token.length < 20 || token.length > 4096) return res.status(400).json({ message: 'Geçersiz bildirim anahtarı.' });
    await PushToken.findOneAndUpdate({ token }, { user: req.karinaUser._id, token, updatedAt: new Date() }, { upsert: true });
    return res.json({ registered: true });
  } catch (error) { return next(error); }
});
app.delete("/api/push-tokens", requireFirebaseUser, async (req, res, next) => {
  try {
    await PushToken.deleteOne({ user: req.karinaUser._id, token: String(req.body.token || '') });
    return res.json({ removed: true });
  } catch (error) { return next(error); }
});
app.get("/api/notifications", requireFirebaseUser, async (req, res, next) => {
  try {
    const notifications = await Notification.find({ recipient: req.karinaUser._id })
      .sort({ createdAt: -1 })
      .limit(50)
      .populate("actor", "fullName username avatarUrl")
      .populate("post", "content")
      .lean();
    return res.json(notifications);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/conversations", requireFirebaseUser, async (req, res, next) => {
  try {
    const conversations = await Conversation.find({ participants: req.karinaUser._id, hiddenFor: { $ne: req.karinaUser._id } })
      .sort({ lastMessageAt: -1 })
      .populate("participants", "fullName username avatarUrl role")
      .lean();
    const unread = await Message.aggregate([
      { $match: { conversation: { $in: conversations.map(c => c._id) }, sender: { $ne: req.karinaUser._id }, readAt: null, deletedAt: null, hiddenFor: { $ne: req.karinaUser._id } } },
      { $group: { _id: "$conversation", count: { $sum: 1 } } },
    ]);
    const counts = new Map(unread.map(item => [item._id.toString(), item.count]));
    const previews = await Message.aggregate([
      { $match: { conversation: { $in: conversations.map(c => c._id) }, hiddenFor: { $ne: req.karinaUser._id } } },
      { $sort: { createdAt: -1, _id: -1 } },
      { $group: { _id: "$conversation", text: { $first: "$text" }, deletedAt: { $first: "$deletedAt" } } },
    ]);
    const previewById = new Map(previews.map(item => [item._id.toString(), item]));
    return res.json(conversations.map((conversation) => ({
      ...conversation,
      lastMessage: previewById.get(conversation._id.toString())?.deletedAt
        ? "Bu mesaj silindi." : (previewById.get(conversation._id.toString())?.text || ""),
      unreadCount: counts.get(conversation._id.toString()) || 0,
      otherUser: conversation.participants.find((person) => !person._id.equals(req.karinaUser._id)),
    })));
  } catch (error) {
    return next(error);
  }
});

app.post("/api/conversations", requireFirebaseUser, async (req, res, next) => {
  try {
    const recipientId = String(req.body.userId || "");
    if (!mongoose.isValidObjectId(recipientId) || recipientId === req.karinaUser._id.toString()) {
      return res.status(400).json({ message: "Mesaj göndermek için geçerli başka bir kullanıcı seç." });
    }
    const recipient = await User.findById(recipientId).select("_id");
    if (!recipient) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    if (await blockedBetween(req.karinaUser._id, recipient._id))
      return res.status(403).json({ message: "Bu kullanıcıya mesaj gönderilemiyor." });
    let conversation = await Conversation.findOne({ participants: { $all: [req.karinaUser._id, recipient._id], $size: 2 } });
    if (!conversation) conversation = await Conversation.create({ participants: [req.karinaUser._id, recipient._id] });
    else await Conversation.updateOne({ _id: conversation._id }, { $pull: { hiddenFor: req.karinaUser._id } });
    await conversation.populate("participants", "fullName username avatarUrl role");
    return res.status(200).json({
      ...conversation.toObject(),
      otherUser: conversation.participants.find((person) => !person._id.equals(req.karinaUser._id)),
    });
  } catch (error) {
    return next(error);
  }
});

app.delete("/api/conversations/:id", requireFirebaseUser, async (req, res, next) => {
  try {
    const { id } = req.params;
    const userId = req.karinaUser._id;
    if (!mongoose.isValidObjectId(id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const conversation = await Conversation.findOne({ _id: id, participants: userId }).select("_id");
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const cutoff = new Date();
    await Message.updateMany({ conversation: id, createdAt: { $lte: cutoff } }, { $addToSet: { hiddenFor: userId } });
    await Notification.deleteMany({ recipient: userId, conversation: id, type: "message", createdAt: { $lte: cutoff } });
    await Conversation.updateOne({ _id: id, participants: userId, lastMessageAt: { $lte: cutoff } }, { $addToSet: { hiddenFor: userId } });
    return res.json({ deleted: true });
  } catch (error) { return next(error); }
});

app.get("/api/conversations/:id/messages", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const conversation = await Conversation.findOne({ _id: req.params.id, participants: req.karinaUser._id });
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const messages = await Message.find({ conversation: conversation._id, hiddenFor: { $ne: req.karinaUser._id } })
      .sort({ createdAt: -1, _id: -1 })
      .limit(200)
      .populate("sender", "fullName username avatarUrl")
      .lean();
    return res.json(messages.reverse().map((message) => ({
      _id: message._id, sender: message.sender, createdAt: message.createdAt,
      readAt: message.readAt, deletedAt: message.deletedAt,
      text: message.deletedAt ? "" : message.text,
      media: message.deletedAt || !message.media?.fileId ? null : { kind: message.media.kind },
      isMine: Boolean(message.sender?._id?.equals(req.karinaUser._id)),
    })));
  } catch (error) {
    return next(error);
  }
});

app.delete("/api/conversations/:id/messages/:messageId", requireFirebaseUser, async (req, res, next) => {
  try {
    const { id, messageId } = req.params;
    const scope = req.query.scope;
    if (!mongoose.isValidObjectId(id) || !mongoose.isValidObjectId(messageId))
      return res.status(404).json({ message: "Mesaj bulunamadı." });
    if (scope !== "me" && scope !== "everyone")
      return res.status(400).json({ message: "Silme seçeneği geçersiz." });
    const conversation = await Conversation.findOne({ _id: id, participants: req.karinaUser._id }).select("_id");
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const message = await Message.findOne({ _id: messageId, conversation: id });
    if (!message) return res.status(404).json({ message: "Mesaj bulunamadı." });
    if (scope === "everyone" && !message.sender.equals(req.karinaUser._id))
      return res.status(403).json({ message: "Yalnızca kendi mesajını herkesten silebilirsin." });
    const notificationMatch = {
      type: "message", conversation: id, actor: message.sender,
      $or: [{ messageId: message._id }, { messageId: null, message: message.text }],
    };
    if (scope === "me") {
      await Message.updateOne({ _id: message._id }, { $addToSet: { hiddenFor: req.karinaUser._id } });
      await Notification.deleteMany({ ...notificationMatch, recipient: req.karinaUser._id });
    } else {
      await Message.updateOne({ _id: message._id }, { $set: { text: "", deletedAt: message.deletedAt || new Date() }, $unset: { media: 1 } });
      if (message.media?.fileId) await chatUploadBucket.delete(message.media.fileId).catch(() => {});
      await Notification.deleteMany(notificationMatch);
      await Conversation.updateOne({ _id: id, lastMessageAt: message.createdAt }, { $set: { lastMessage: "Bu mesaj silindi." } });
    }
    return res.json({ deleted: true });
  } catch (error) { return next(error); }
});

app.patch("/api/conversations/:id/read", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const conversation = await Conversation.findOne({ _id: req.params.id, participants: req.karinaUser._id }).select("_id");
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const readAt = new Date();
    await Message.updateMany({ conversation: conversation._id, sender: { $ne: req.karinaUser._id }, readAt: null, hiddenFor: { $ne: req.karinaUser._id } }, { $set: { readAt } });
    await Notification.updateMany({ recipient: req.karinaUser._id, conversation: conversation._id, type: "message", readAt: null }, { $set: { readAt } });
    return res.json({ updated: true });
  } catch (error) { return next(error); }
});

app.post("/api/conversations/:id/messages", requireFirebaseUser, chatUpload.single("media"), async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const text = typeof req.body?.text === "string" ? req.body.text.trim() : "";
    if ((!text && !req.file) || text.length > 2000) return res.status(400).json({ message: "Mesaj veya dosya ekle." });
    const conversation = await Conversation.findOne({ _id: req.params.id, participants: req.karinaUser._id });
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const recipient = conversation.participants.find((person) => !person.equals(req.karinaUser._id));
    if (recipient && await blockedBetween(req.karinaUser._id, recipient))
      return res.status(403).json({ message: "Bu kullanıcıya mesaj gönderilemiyor." });
    const media = req.file ? {
      fileId: await storeChatMedia(req.file),
      kind: req.file.mimetype.startsWith("image/") ? "image" : "audio",
      contentType: req.file.mimetype,
    } : undefined;
    let message;
    try {
      message = await Message.create({ conversation: conversation._id, sender: req.karinaUser._id, text, media });
    } catch (error) {
      if (media) await chatUploadBucket.delete(media.fileId).catch(() => {});
      throw error;
    }
    const preview = text || (media?.kind === "image" ? "Fotoğraf" : "Sesli mesaj");
    conversation.lastMessage = preview;
    conversation.lastMessageAt = message.createdAt;
    await conversation.save();
    await Conversation.updateOne({ _id: conversation._id }, { $pull: { hiddenFor: { $in: conversation.participants } } });
    if (recipient) {
      try {
        await Notification.create({ recipient, actor: req.karinaUser._id, conversation: conversation._id, messageId: message._id, type: "message", message: preview });
      } catch (notificationError) {
        console.error("Mesaj bildirimi kaydedilemedi:", notificationError.message);
      }
      // Push delivery must never turn a successfully saved message into a failed send.
      sendMessagePush(recipient, conversation._id, req.karinaUser.fullName)
        .catch(error => console.error('Mesaj anlık bildirimi gönderilemedi:', error.message));
    }
    await message.populate("sender", "fullName username avatarUrl");
    return res.status(201).json({ ...message.toObject(), isMine: true });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts", requireFirebaseUser, postUpload.fields([
  { name: "image", maxCount: 1 },
  { name: "images", maxCount: 5 },
  { name: "attachments", maxCount: 5 },
]), async (req, res, next) => {
  try {
    const content = typeof req.body.content === "string" ? req.body.content.trim() : "";
    const image = req.files?.image?.[0];
    const images = req.files?.images ?? [];
    const documents = req.files?.attachments ?? [];
    const options = postOptions(req.body);
    if (content.length > 2200) return res.status(400).json({ message: "Açıklama en fazla 2200 karakter olabilir." });
    if (!content && !image && !images.length && documents.length === 0 && options.status !== "draft") {
      return res.status(400).json({ message: "Bir metin yaz, fotoğraf veya belge ekle." });
    }

    let tags = [];
    if (typeof req.body.tags === "string") {
      try {
        const parsedTags = JSON.parse(req.body.tags);
        if (Array.isArray(parsedTags)) tags = parsedTags.map(String).slice(0, 8);
      } catch {
        tags = [];
      }
    }

    const imageId = image ? await storePostUpload(image) : null;
    const imageIds = await Promise.all(images.map(storePostUpload));
    const documentIds = await Promise.all(documents.map(storePostUpload));
    const publicBaseUrl = `${req.protocol}://${req.get("host")}`;
    const post = await Post.create({
      author: req.karinaUser._id,
      content,
      ...options,
      tags: contentTags(content, options.tags.length ? options.tags : tags),
      imageUrls: imageIds.map(id => `${publicBaseUrl}/api/uploads/${id}`),
      imageUrl: imageId ? `${publicBaseUrl}/api/uploads/${imageId}` : imageIds.length ? `${publicBaseUrl}/api/uploads/${imageIds[0]}` : "",
      attachments: documents.map((file, index) => ({
        name: path.basename(file.originalname),
        url: `${publicBaseUrl}/api/uploads/${documentIds[index]}`,
        mimeType: file.mimetype,
        size: file.size,
      })),
    });
    const savedPost = await Post.findById(post._id)
      .populate("author", "fullName username role avatarUrl")
      .lean();
    return res.status(201).json({ ...savedPost, isOwner: true });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts/:id/like", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    const post = await accessiblePost(req.params.id, req.karinaUser);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });

    const userId = req.karinaUser._id;
    const index = post.likes.findIndex((likeId) => likeId.equals(userId));
    const liked = index < 0;
    if (liked) {
      post.likes.push(userId);
      if (!post.author.equals(userId)) {
        await Notification.create({
          recipient: post.author,
          actor: userId,
          type: "like",
          post: post._id,
        });
      }
    } else {
      post.likes.splice(index, 1);
      await Notification.deleteMany({ recipient: post.author, actor: userId, type: "like", post: post._id });
    }
    await post.save();
    return res.json({ liked, likesCount: post.likes.length });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts/:id/comments", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    const text = typeof req.body.text === "string" ? req.body.text.trim() : "";
    if (!text || text.length > 1000) {
      return res.status(400).json({ message: "Yorum 1-1000 karakter olmalı." });
    }
    const post = await accessiblePost(req.params.id, req.karinaUser);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    if (post.commentsEnabled === false) return res.status(403).json({ message: "Bu gönderide yorumlar kapalı." });
    const parentId = req.body.parentId || null;
    if (parentId && (!mongoose.isValidObjectId(parentId) || !post.comments.id(parentId) ||
        post.comments.id(parentId).parentId)) {
      return res.status(400).json({ message: "Yanıtlanacak yorum bulunamadı." });
    }
    post.comments.push({ user: req.karinaUser._id, text, parentId });
    await post.save();
    await post.populate("comments.user", "fullName username");
    const recipient = parentId ? post.comments.id(parentId).user._id : post.author;
    if (!recipient.equals(req.karinaUser._id)) {
      await Notification.create({ recipient, actor: req.karinaUser._id, type: "comment", post: post._id });
    }
    return res.status(201).json(post.comments[post.comments.length - 1]);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/posts/:id/detail", requireFirebaseUser, async (req, res, next) => {
  try {
    const post = await accessiblePost(req.params.id, req.karinaUser);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    await post.populate([{ path: "author", select: "fullName username role avatarUrl" },
      { path: "comments.user", select: "fullName username avatarUrl" }]);
    const data = post.toObject();
    data.comments = data.comments.map(comment => ({ ...comment,
      isLiked: (comment.likes || []).some(id => id.equals(req.karinaUser._id)) }));
    return res.json({ ...data, isLiked: post.likes.some(id => id.equals(req.karinaUser._id)) });
  } catch (error) { return next(error); }
});

app.get("/api/posts/:id/likers", requireFirebaseUser, async (req, res, next) => {
  try {
    const post = await accessiblePost(req.params.id, req.karinaUser);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    const hidden = await hiddenUsers(req.karinaUser);
    const users = await User.find({ _id: { $in: post.likes, $nin: hidden } })
      .select("fullName username role avatarUrl followers following").lean();
    return res.json(users.map(user => ({ ...user, followed: (req.karinaUser.following || [])
      .some(id => id.equals(user._id)), isSelf: user._id.equals(req.karinaUser._id) })));
  } catch (error) { return next(error); }
});

app.post("/api/posts/:id/comments/:commentId/like", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.commentId)) return res.status(404).json({ message: "Yorum bulunamadı." });
    const post = await accessiblePost(req.params.id, req.karinaUser);
    const comment = post?.comments.id(req.params.commentId);
    if (!comment) return res.status(404).json({ message: "Yorum bulunamadı." });
    const index = comment.likes.findIndex(id => id.equals(req.karinaUser._id));
    if (index < 0) comment.likes.push(req.karinaUser._id); else comment.likes.splice(index, 1);
    await post.save();
    return res.json({ liked: index < 0, likesCount: comment.likes.length });
  } catch (error) { return next(error); }
});

app.get("/api/users/me/drafts", requireFirebaseUser, async (req, res, next) => {
  try {
    return res.json(await Post.find({ author: req.karinaUser._id, status: "draft" }).sort({ updatedAt: -1 }).lean());
  } catch (error) { return next(error); }
});

app.patch("/api/posts/:id", requireFirebaseUser, postUpload.fields([
  { name: "images", maxCount: 5 },
  { name: "attachments", maxCount: 5 },
]), async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Gönderi bulunamadı." });
    const post = await Post.findOne({ _id: req.params.id, author: req.karinaUser._id });
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    const content = typeof req.body.content === "string" ? req.body.content.trim() : post.content;
    const options = postOptions(req.body);
    let retained;
    try { retained = JSON.parse(req.body.existingImages || "[]"); } catch { retained = []; }
    const allowed = new Set([post.imageUrl, ...post.imageUrls].filter(Boolean));
    retained = Array.isArray(retained) ? retained.filter(url => allowed.has(url)) : [];
    const uploads = req.files?.images ?? [];
    const documents = req.files?.attachments ?? [];
    if (post.attachments.length + documents.length > 5) return res.status(400).json({ message: "En fazla 5 belge eklenebilir." });
    if (retained.length + uploads.length > 5 || content.length > 2200 ||
        (!content && !retained.length && !uploads.length && !post.attachments.length && options.status !== "draft")) {
      return res.status(400).json({ message: "Gönderi bilgilerini kontrol et." });
    }
    const ids = await Promise.all(uploads.map(storePostUpload));
    const base = `${req.protocol}://${req.get("host")}`;
    const newUrls = ids.map(id => `${base}/api/uploads/${id}`);
    let order;
    try { order = JSON.parse(req.body.imageOrder || "[]"); } catch { order = []; }
    const ordered = Array.isArray(order) ? order.map(item =>
      typeof item === "number" ? newUrls[item] : retained.includes(item) ? item : null).filter(Boolean) : [];
    post.imageUrls = ordered.length === retained.length + newUrls.length ? ordered : [...retained, ...newUrls];
    post.imageUrl = post.imageUrls[0] || "";
    const documentIds = await Promise.all(documents.map(storePostUpload));
    post.attachments.push(...documents.map((file, index) => ({
      name: path.basename(file.originalname), url: `${base}/api/uploads/${documentIds[index]}`,
      mimeType: file.mimetype, size: file.size,
    })));
    post.content = content;
    Object.assign(post, options);
    post.tags = contentTags(content, options.tags);
    await post.save();
    await post.populate("author", "fullName username role avatarUrl");
    return res.json(post);
  } catch (error) { return next(error); }
});

app.delete("/api/posts/:id", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Gönderi bulunamadı." });
    const post = await Post.findOneAndDelete({ _id: req.params.id, author: req.karinaUser._id });
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    await Notification.deleteMany({ post: post._id });
    return res.json({ deleted: true });
  } catch (error) { return next(error); }
});

app.get("/api/feed/explore", optionalFirebaseUser, async (req, res, next) => {
  try {
    const hidden = await hiddenUsers(req.karinaUser);
    const postQuery = { ...visiblePosts(req.karinaUser), author: { $nin: hidden } };
    const projectQuery = { owner: { $nin: hidden } };
    if (typeof req.query.tag === "string" && req.query.tag.trim()) {
      postQuery.tags = { $regex: `^${escapeRegex(req.query.tag.trim().replace(/^#/, ""))}$`, $options: "i" };
      projectQuery._id = { $exists: false };
    }
    if (typeof req.query.topic === "string" && req.query.topic.trim()) {
      const topic = escapeRegex(req.query.topic.trim());
      postQuery.tags = { $regex: topic, $options: "i" };
      projectQuery.topic = { $regex: topic, $options: "i" };
    }
    if (typeof req.query.search === "string" && req.query.search.trim()) {
      const search = escapeRegex(req.query.search.trim());
      postQuery.content = { $regex: search, $options: "i" };
      projectQuery.title = { $regex: search, $options: "i" };
    }
    const [posts, projects] = await Promise.all([
      Post.find(postQuery)
        .sort({ likes: -1, createdAt: -1 })
        .limit(40)
        .populate("author", "fullName username role avatarUrl")
        .lean(),
      Project.find(projectQuery)
        .sort({ likes: -1, createdAt: -1 })
        .limit(40)
        .populate("owner", "fullName username role avatarUrl")
        .lean(),
    ]);
    const items = [
      ...posts.map((item) => ({ type: "post", createdAt: item.createdAt, item: {
        ...item, isOwner: Boolean(req.karinaUser && item.author?._id?.equals(req.karinaUser._id)),
        isLiked: Boolean(req.karinaUser && (item.likes || []).some(id => id.equals(req.karinaUser._id))),
      } })),
      ...projects.map((item) => ({ type: item.type || "project", createdAt: item.createdAt, item })),
    ].sort((left, right) => (right.item.likes?.length || 0) - (left.item.likes?.length || 0));
    res.json(items);
  } catch (error) {
    next(error);
  }
});

app.get("/api/users", requireFirebaseUser, async (req, res, next) => {
  try {
    const query = { _id: { $nin: [req.karinaUser._id, ...await hiddenUsers(req.karinaUser)] } };
    if (typeof req.query.skill === "string" && req.query.skill.trim()) {
      query.skills = { $regex: escapeRegex(req.query.skill.trim()), $options: "i" };
    }
    if (typeof req.query.search === "string" && req.query.search.trim()) {
      const search = escapeRegex(req.query.search.trim());
      query.$or = [
        { fullName: { $regex: search, $options: "i" } },
        { username: { $regex: search, $options: "i" } },
      ];
    }
    const users = await User.find(query)
      .select("fullName username role skills bio avatarUrl")
      .sort({ points: -1, createdAt: -1 })
      .limit(100)
      .lean();
    res.json(users);
  } catch (error) {
    next(error);
  }
});

app.get("/api/users/me/blocked", requireFirebaseUser, async (req, res, next) => {
  try {
    const me = await User.findById(req.karinaUser._id)
      .populate("blockedUsers", "fullName username role avatarUrl").lean();
    return res.json(me?.blockedUsers || []);
  } catch (error) { return next(error); }
});
app.post("/api/users/:id/block", requireFirebaseUser, async (req, res, next) => {
  const id = req.params.id, me = req.karinaUser._id;
  if (!mongoose.isValidObjectId(id) || id === me.toString() || typeof req.body?.blocked !== "boolean")
    return res.status(400).json({ message: "Geçerli bir kullanıcı seç." });
  try {
    if (!await User.exists({ _id: id })) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    const blocked = req.body.blocked;
    await User.updateOne({ _id: me }, blocked ? { $addToSet: { blockedUsers: id } } : { $pull: { blockedUsers: id } });
    if (blocked) {
      await User.updateMany({ _id: { $in: [me, id] } }, [
        { $set: { followers: { $setDifference: ["$followers", [me, new mongoose.Types.ObjectId(id)]] },
          following: { $setDifference: ["$following", [me, new mongoose.Types.ObjectId(id)]] } } },
      ]);
    }
    return res.json({ blocked });
  } catch (error) { return next(error); }
});
app.post("/api/reports", requireFirebaseUser, async (req, res, next) => {
  const { userId, postId, reason, detail } = req.body || {};
  const reasons = ["Spam veya yanıltıcı içerik", "Taciz veya nefret söylemi", "Telif / izinsiz kod paylaşımı", "Sahte profil", "Diğer"];
  if (!reasons.includes(reason) || (!mongoose.isValidObjectId(userId) && !mongoose.isValidObjectId(postId)))
    return res.status(400).json({ message: "Şikâyet bilgileri geçersiz." });
  try {
    await Report.create({ reporter: req.karinaUser._id,
      targetUser: mongoose.isValidObjectId(userId) ? userId : null,
      post: mongoose.isValidObjectId(postId) ? postId : null,
      reason, detail: typeof detail === "string" ? detail.slice(0, 2000) : "" });
    return res.status(201).json({ submitted: true });
  } catch (error) { return next(error); }
});
app.delete("/api/users/me", requireFirebaseUser, async (req, res, next) => {
  if (req.body?.confirm !== "DELETE" || !req.firebaseClaims?.auth_time ||
      Date.now() / 1000 - req.firebaseClaims.auth_time > 300) {
    return res.status(403).json({ message: "Hesabı silmek için yeniden giriş yap." });
  }
  try {
    const id = req.karinaUser._id;
    const posts = await Post.find({ author: id }).select("_id").lean();
    const conversations = await Conversation.find({ participants: id }).select("_id").lean();
    await Promise.all([
      Post.deleteMany({ author: id }),
      Post.updateMany({}, { $pull: { likes: id, comments: { user: id } } }),
      Project.deleteMany({ owner: id }),
      Notification.deleteMany({ $or: [{ recipient: id }, { actor: id }, { post: { $in: posts.map(p => p._id) } }] }),
      Message.deleteMany({ conversation: { $in: conversations.map(c => c._id) } }),
      Conversation.deleteMany({ participants: id }),
      User.updateMany({}, { $pull: { followers: id, following: id } }),
    ]);
    await User.deleteOne({ _id: id });
    return res.json({ deleted: true });
  } catch (error) { return next(error); }
});

app.patch("/api/users/me/profile", requireFirebaseUser, postUpload.single("image"), async (req, res, next) => {
  let newAvatarId;
  try {
    const input = req.body || {};
    const updates = {};
    for (const [key, max] of Object.entries({ fullName: 80, username: 30, bio: 300, githubUrl: 300, portfolioUrl: 300 })) {
      if (typeof input[key] === "string") {
        const value = input[key].trim();
        if (value.length > max) return res.status(400).json({ message: "Profil alanı çok uzun." });
        updates[key] = value;
      }
    }
    if (updates.fullName === "" || (updates.username !== undefined && !/^[a-zA-Z0-9_]{3,30}$/.test(updates.username))) {
      return res.status(400).json({ message: "Ad veya kullanıcı adı geçersiz." });
    }
    let skills = input.skills;
    if (typeof skills === "string") {
      try { skills = JSON.parse(skills); } catch { return res.status(400).json({ message: "Yetenekler geçersiz." }); }
    }
    if (Array.isArray(skills)) {
      updates.skills = skills.filter(v => typeof v === "string").map(v => v.trim().slice(0, 30)).filter(Boolean).slice(0, 12);
    }
    if (req.file) {
      const bytes = req.file.buffer;
      const validImage = (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) ||
        bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10])) ||
        ["GIF87a", "GIF89a"].includes(bytes.subarray(0, 6).toString("ascii")) ||
        (bytes.subarray(0, 4).toString("ascii") === "RIFF" && bytes.subarray(8, 12).toString("ascii") === "WEBP");
      if (!validImage) return res.status(400).json({ message: "Geçerli bir fotoğraf seç." });
      newAvatarId = await storePostUpload(req.file);
      updates.avatarUrl = `${req.protocol}://${req.get("host")}/api/uploads/${newAvatarId}`;
      updates.avatarUploadId = newAvatarId;
      updates.avatarCustomized = true;
    } else if (input.removeAvatar === true || input.removeAvatar === "true") {
      updates.avatarUrl = "";
      updates.avatarUploadId = "";
      updates.avatarCustomized = true;
    }
    const person = await User.findByIdAndUpdate(req.karinaUser._id, { $set: updates }, { new: true, runValidators: true })
      .select("fullName username role skills bio avatarUrl githubUrl portfolioUrl");
    if (!person) return res.status(404).json({ message: "Hesap bulunamadı." });
    if (updates.avatarCustomized && req.karinaUser.avatarUploadId &&
        req.karinaUser.avatarUploadId !== newAvatarId) {
      await postUploadBucket.delete(new mongoose.Types.ObjectId(req.karinaUser.avatarUploadId)).catch(() => {});
    }
    return res.json(person);
  } catch (error) {
    if (newAvatarId) await postUploadBucket.delete(new mongoose.Types.ObjectId(newAvatarId)).catch(() => {});
    if (error.code === 11000) return res.status(409).json({ message: "Bu kullanıcı adı kullanılıyor." });
    return next(error);
  }
});

app.get("/api/users/me/social", requireFirebaseUser, async (req, res, next) => {
  try {
    const person = await User.findById(req.karinaUser._id)
      .select("followers following")
      .populate("followers", "fullName username avatarUrl role")
      .populate("following", "fullName username avatarUrl role")
      .lean();
    if (!person) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    return res.json({ ...person, followersCount: person.followers.length });
  } catch (error) { return next(error); }
});

app.get("/api/users/:id", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    if (await blockedBetween(req.karinaUser._id, req.params.id))
      return res.status(403).json({ message: "Bu profile erişilemiyor." });
    const person = await User.findById(req.params.id)
      .select("fullName username role skills bio avatarUrl githubUrl portfolioUrl followers following")
      .populate("followers", "fullName username avatarUrl role")
      .populate("following", "fullName username avatarUrl role")
      .lean();
    if (!person) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    const followed = person.followers.some((user) => user._id.equals(req.karinaUser._id));
    const posts = await Post.find({ ...visiblePosts(req.karinaUser), author: person._id }).sort({ createdAt: -1 }).limit(30).populate("author", "fullName username role avatarUrl").populate("comments.user", "fullName username").lean();
    const projects = await Project.find({ owner: person._id }).sort({ createdAt: -1 }).limit(30).lean();
    return res.json({
      ...person,
      projects,
      isSelf: person._id.equals(req.karinaUser._id),
      followed,
      followersCount: person.followers.length,
      posts: posts.map((post) => ({
        ...post,
        isOwner: person._id.equals(req.karinaUser._id),
        isLiked: (post.likes || []).some((userId) => userId.equals(req.karinaUser._id)),
      })),
    });
  } catch (error) { return next(error); }
});

app.post("/api/users/:id/follow", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    const actorId = req.karinaUser._id;
    if (await blockedBetween(actorId, req.params.id))
      return res.status(403).json({ message: "Bu kullanıcı takip edilemiyor." });
    if (req.params.id.toLowerCase() === actorId.toString().toLowerCase()) {
      return res.status(400).json({ message: "Kendi hesabını takip edemezsin." });
    }
    const result = await setFollowRelationship(User, actorId, req.params.id, req.body?.followed);
    if (!result) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    if (result.changed) {
      try {
        if (result.followed) await Notification.create({ recipient: req.params.id, actor: actorId, type: "follow" });
        else await Notification.deleteOne({ recipient: req.params.id, actor: actorId, type: "follow" });
      } catch (notificationError) {
        console.error("Takip bildirimi kaydedilemedi:", notificationError.message);
      }
    }
    return res.json({ followed: result.followed, followersCount: result.followersCount });
  } catch (error) { return next(error); }
});

app.get("/api/leaderboard", async (_req, res, next) => {
  try {
    const users = await User.find()
      .select("fullName username avatarUrl points skills")
      .sort({ points: -1 })
      .limit(50)
      .lean();
    res.json(users.map((user, index) => ({ ...user, rank: index + 1 })));
  } catch (error) {
    next(error);
  }
});

app.get("/api/code/languages", async (_req, res, next) => {
  try {
    return res.json(await getTioLanguages());
  } catch (error) {
    return next(error);
  }
});

app.post("/api/code/run", async (req, res) => {
  const { language, code, stdin } = req.body ?? {};
  try {
    const result = await runTioCode({ language, code, stdin });
    return res.json(result);
  } catch (error) {
    const isInputError = /Bir dil seç|karakter olabilir|girdi alanı|dil şu anda/.test(error.message);
    return res.status(isInputError ? 400 : 503).json({
      success: false,
      output: "",
      error: isInputError
        ? error.message
        : "Kod çalıştırma hizmetine ulaşılamadı. İnternet bağlantını kontrol edip tekrar dene.",
    });
  }
});

const webBuildDirectory = path.join(__dirname, "build", "web");
if (fs.existsSync(path.join(webBuildDirectory, "index.html"))) {
  app.use(express.static(webBuildDirectory));
  app.use((req, res, next) => {
    if (req.method !== "GET" || req.path.startsWith("/api/") || req.path.startsWith("/uploads/")) {
      return next();
    }
    res.sendFile(path.join(webBuildDirectory, "index.html"));
  });
}

app.use((error, _req, res, _next) => {
  if (error instanceof multer.MulterError) {
    return res.status(400).json({ message: "Her fotoğraf/belge en fazla 10 MB olabilir; bir gönderiye en fazla 5 belge ekleyebilirsin." });
  }
  if (error.message?.startsWith("Fotoğraf için")) {
    return res.status(400).json({ message: error.message });
  }
  console.error(error);
  res.status(500).json({ message: "Sunucuda beklenmeyen bir hata oluştu." });
});

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

const port = Number(process.env.PORT || 5000);
const mongoUri = process.env.MONGODB_URI;

if (!mongoUri) {
  console.error("MONGODB_URI tanımlı değil. .env dosyasını yapılandırın.");
  process.exitCode = 1;
} else {
  mongoose
    .connect(mongoUri)
    .then(() => {
      postUploadBucket = new mongoose.mongo.GridFSBucket(mongoose.connection.db, {
        bucketName: "buildlab_uploads",
      });
      chatUploadBucket = new mongoose.mongo.GridFSBucket(mongoose.connection.db, {
        bucketName: "karina_chat_media",
      });
      app.listen(port, "0.0.0.0", () => {
        console.log(`Kariyer API hazır: http://localhost:${port}`);
      });
    })
    .catch((error) => {
      console.error("MongoDB bağlantısı kurulamadı:", error.message);
      process.exitCode = 1;
    });
}
