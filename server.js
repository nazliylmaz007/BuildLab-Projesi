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
const Project = require("./models/Project");
const User = require("./models/User");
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
  limits: { fileSize: 10 * 1024 * 1024, files: 6 },
  fileFilter: (_req, file, callback) => {
    const isAllowed = file.fieldname === "image"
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
        let user = await User.findOne({ firebaseUid: claims.sub });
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
            fullName: claims.name || claims.email || "BuildLab kullanıcısı",
            avatarUrl: claims.picture || "",
            password: crypto.randomBytes(32).toString("hex"),
          });
        } else if (claims.name || claims.picture) {
          if (claims.name) user.fullName = claims.name;
          if (claims.picture) user.avatarUrl = claims.picture;
          await user.save();
        }

        req.buildlabUser = user;
        return next();
      } catch (dbError) {
        return next(dbError);
      }
    },
  );
}

app.get("/api/health", (_req, res) => {
  const connected = mongoose.connection.readyState === 1;
  res.status(connected ? 200 : 503).json({
    status: connected ? "healthy" : "unavailable",
    database: connected ? "connected" : "disconnected",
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

app.get("/api/projects", async (req, res, next) => {
  try {
    const query = {};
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
      owner: req.buildlabUser._id,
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

app.get("/api/posts", async (req, res, next) => {
  try {
    const query = {};
    if (typeof req.query.tag === "string" && req.query.tag.trim()) {
      query.tags = { $regex: escapeRegex(req.query.tag.trim()), $options: "i" };
    }
    const posts = await Post.find(query)
      .sort({ createdAt: -1 })
      .populate("author", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username")
      .lean();
    res.json(posts);
  } catch (error) {
    next(error);
  }
});

app.get("/api/users/me/posts", requireFirebaseUser, async (req, res, next) => {
  try {
    const posts = await Post.find({ author: req.buildlabUser._id })
      .sort({ createdAt: -1 })
      .populate("author", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username")
      .lean();
    return res.json(posts.map((post) => ({
      ...post,
      isLiked: (post.likes || []).some((userId) => userId.equals(req.buildlabUser._id)),
    })));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/notifications", requireFirebaseUser, async (req, res, next) => {
  try {
    const notifications = await Notification.find({ recipient: req.buildlabUser._id })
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
    const conversations = await Conversation.find({ participants: req.buildlabUser._id })
      .sort({ lastMessageAt: -1 })
      .populate("participants", "fullName username avatarUrl role")
      .lean();
    return res.json(conversations.map((conversation) => ({
      ...conversation,
      otherUser: conversation.participants.find((person) => !person._id.equals(req.buildlabUser._id)),
    })));
  } catch (error) {
    return next(error);
  }
});

app.post("/api/conversations", requireFirebaseUser, async (req, res, next) => {
  try {
    const recipientId = String(req.body.userId || "");
    if (!mongoose.isValidObjectId(recipientId) || recipientId === req.buildlabUser._id.toString()) {
      return res.status(400).json({ message: "Mesaj göndermek için geçerli başka bir kullanıcı seç." });
    }
    const recipient = await User.findById(recipientId).select("_id");
    if (!recipient) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    let conversation = await Conversation.findOne({ participants: { $all: [req.buildlabUser._id, recipient._id], $size: 2 } });
    if (!conversation) conversation = await Conversation.create({ participants: [req.buildlabUser._id, recipient._id] });
    await conversation.populate("participants", "fullName username avatarUrl role");
    return res.status(200).json({
      ...conversation.toObject(),
      otherUser: conversation.participants.find((person) => !person._id.equals(req.buildlabUser._id)),
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/conversations/:id/messages", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const conversation = await Conversation.findOne({ _id: req.params.id, participants: req.buildlabUser._id });
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const messages = await Message.find({ conversation: conversation._id })
      .sort({ createdAt: 1 })
      .limit(200)
      .populate("sender", "fullName username avatarUrl")
      .lean();
    return res.json(messages.map((message) => ({ ...message, isMine: message.sender._id.equals(req.buildlabUser._id) })));
  } catch (error) {
    return next(error);
  }
});

app.post("/api/conversations/:id/messages", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const text = typeof req.body.text === "string" ? req.body.text.trim() : "";
    if (!text || text.length > 2000) return res.status(400).json({ message: "Mesaj 1-2000 karakter olmalı." });
    const conversation = await Conversation.findOne({ _id: req.params.id, participants: req.buildlabUser._id });
    if (!conversation) return res.status(404).json({ message: "Sohbet bulunamadı." });
    const recipient = conversation.participants.find((person) => !person.equals(req.buildlabUser._id));
    const message = await Message.create({ conversation: conversation._id, sender: req.buildlabUser._id, text });
    conversation.lastMessage = text;
    conversation.lastMessageAt = message.createdAt;
    await conversation.save();
    await Notification.create({ recipient, actor: req.buildlabUser._id, type: "message", message: text });
    await message.populate("sender", "fullName username avatarUrl");
    return res.status(201).json({ ...message.toObject(), isMine: true });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts", requireFirebaseUser, postUpload.fields([
  { name: "image", maxCount: 1 },
  { name: "attachments", maxCount: 5 },
]), async (req, res, next) => {
  try {
    const content = typeof req.body.content === "string" ? req.body.content.trim() : "";
    const image = req.files?.image?.[0];
    const documents = req.files?.attachments ?? [];
    if (!content && !image && documents.length === 0) {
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
    const documentIds = await Promise.all(documents.map(storePostUpload));
    const publicBaseUrl = `${req.protocol}://${req.get("host")}`;
    const post = await Post.create({
      author: req.buildlabUser._id,
      content,
      tags,
      imageUrl: imageId ? `${publicBaseUrl}/api/uploads/${imageId}` : "",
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
    return res.status(201).json(savedPost);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts/:id/like", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    const post = await Post.findById(req.params.id);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });

    const userId = req.buildlabUser._id;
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
    const post = await Post.findById(req.params.id);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    post.comments.push({ user: req.buildlabUser._id, text });
    await post.save();
    await post.populate("comments.user", "fullName username");
    return res.status(201).json(post.comments[post.comments.length - 1]);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/feed/explore", async (req, res, next) => {
  try {
    const postQuery = {};
    const projectQuery = {};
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
      ...posts.map((item) => ({ type: "post", createdAt: item.createdAt, item })),
      ...projects.map((item) => ({ type: item.type || "project", createdAt: item.createdAt, item })),
    ].sort((left, right) => (right.item.likes?.length || 0) - (left.item.likes?.length || 0));
    res.json(items);
  } catch (error) {
    next(error);
  }
});

app.get("/api/users", requireFirebaseUser, async (req, res, next) => {
  try {
    const query = { _id: { $ne: req.buildlabUser._id } };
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

app.get("/api/users/me/social", requireFirebaseUser, async (req, res, next) => {
  try {
    const person = await User.findById(req.buildlabUser._id)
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
    const person = await User.findById(req.params.id)
      .select("fullName username role skills bio avatarUrl githubUrl portfolioUrl followers following")
      .populate("followers", "fullName username avatarUrl role")
      .populate("following", "fullName username avatarUrl role")
      .lean();
    if (!person) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    const followed = person.followers.some((user) => user._id.equals(req.buildlabUser._id));
    const posts = await Post.find({ author: person._id }).sort({ createdAt: -1 }).limit(30).populate("author", "fullName username role avatarUrl").lean();
    return res.json({
      ...person,
      isSelf: person._id.equals(req.buildlabUser._id),
      followed,
      followersCount: person.followers.length,
      posts: posts.map((post) => ({
        ...post,
        isLiked: (post.likes || []).some((userId) => userId.equals(req.buildlabUser._id)),
      })),
    });
  } catch (error) { return next(error); }
});

app.post("/api/users/:id/follow", requireFirebaseUser, async (req, res, next) => {
  try {
    if (!mongoose.isValidObjectId(req.params.id) || req.params.id === req.buildlabUser._id.toString()) return res.status(400).json({ message: "Kendi hesabını takip edemezsin." });
    const target = await User.findById(req.params.id);
    if (!target) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    const me = req.buildlabUser;
    const alreadyFollowing = me.following.some((id) => id.equals(target._id));
    const followed = typeof req.body?.followed === "boolean" ? req.body.followed : !alreadyFollowing;
    const operation = followed ? "$addToSet" : "$pull";
    await Promise.all([
      User.updateOne({ _id: me._id }, { [operation]: { following: target._id } }),
      User.updateOne({ _id: target._id }, { [operation]: { followers: me._id } }),
    ]);
    if (followed !== alreadyFollowing) {
      try {
        if (followed) await Notification.create({ recipient: target._id, actor: me._id, type: "follow" });
        else await Notification.deleteOne({ recipient: target._id, actor: me._id, type: "follow" });
      } catch (notificationError) {
        console.error("Takip bildirimi kaydedilemedi:", notificationError.message);
      }
    }
    const updated = await User.findById(target._id).select("followers").lean();
    return res.json({ followed, followersCount: updated.followers.length });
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
      app.listen(port, "0.0.0.0", () => {
        console.log(`Kariyer API hazır: http://localhost:${port}`);
      });
    })
    .catch((error) => {
      console.error("MongoDB bağlantısı kurulamadı:", error.message);
      process.exitCode = 1;
    });
}
