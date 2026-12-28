require("dotenv").config();

const bcrypt = require("bcryptjs");
const cors = require("cors");
const express = require("express");
const fs = require("node:fs");
const path = require("node:path");
const https = require("node:https");
const multer = require("multer");
const { randomUUID } = require("node:crypto");
const jwt = require("jsonwebtoken");
const mongoose = require("mongoose");
const auth = require("./middleware/auth");
const Career = require("./models/Career");
const Event = require("./models/Event");
const Message = require("./models/Message");
const Notification = require("./models/Notification");
const Post = require("./models/Post");
const Project = require("./models/Project");
const Report = require("./models/Report");
const User = require("./models/User");

const app = express();

app.use(cors());
app.use(express.json({ limit: "8mb" }));

const avatarUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 3 * 1024 * 1024, files: 1 },
  fileFilter: (_req, file, callback) => {
    callback(null, ["image/jpeg", "image/png", "image/webp"].includes(file.mimetype));
  },
});

const avatarDirectory = path.join(__dirname, "uploads", "avatars");
app.use("/uploads/avatars", express.static(avatarDirectory, {
  dotfiles: "deny",
  index: false,
  setHeaders: (response) => response.setHeader("X-Content-Type-Options", "nosniff"),
}));

function isNonEmptyString(value, maxLength) {
  return typeof value === "string" && value.trim().length > 0 && value.trim().length <= maxLength;
}

function parseAttachments(value) {
  if (value === undefined) return [];
  if (!Array.isArray(value) || value.length > 5) return null;

  const supportedTypes = {
    pdf: "application/pdf",
    zip: "application/zip",
    dart: "text/x-dart",
    js: "text/javascript",
    ts: "text/typescript",
    py: "text/x-python",
    java: "text/x-java-source",
    html: "text/html",
    css: "text/css",
    txt: "text/plain",
    md: "text/markdown",
    png: "image/png",
    jpg: "image/jpeg",
    jpeg: "image/jpeg",
    webp: "image/webp",
  };
  const result = [];
  let totalBytes = 0;
  for (const item of value) {
    if (
      !item ||
      typeof item.name !== "string" ||
      item.name.length > 160 ||
      path.basename(item.name) !== item.name ||
      typeof item.mimeType !== "string" ||
      typeof item.dataBase64 !== "string" ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(item.dataBase64)
    ) {
      return null;
    }

    const extension = path.extname(item.name).slice(1).toLowerCase();
    if (supportedTypes[extension] !== item.mimeType) return null;
    const bytes = Buffer.from(item.dataBase64, "base64");
    if (
      bytes.length === 0 ||
      bytes.length > 1024 * 1024 ||
      bytes.toString("base64") !== item.dataBase64
    ) {
      return null;
    }
    totalBytes += bytes.length;
    if (totalBytes > 5 * 1024 * 1024) return null;

    if (
      (item.mimeType === "application/pdf" &&
        bytes.subarray(0, 5).toString() !== "%PDF-") ||
      (item.mimeType === "application/zip" &&
        bytes.subarray(0, 2).toString("hex") !== "504b") ||
      (item.mimeType === "image/png" &&
        bytes.subarray(0, 8).toString("hex") !== "89504e470d0a1a0a") ||
      (item.mimeType === "image/jpeg" &&
        bytes.subarray(0, 3).toString("hex") !== "ffd8ff") ||
      (item.mimeType === "image/webp" &&
        (bytes.subarray(0, 4).toString() !== "RIFF" ||
          bytes.subarray(8, 12).toString() !== "WEBP"))
    ) {
      return null;
    }

    if (item.mimeType.startsWith("text/") && bytes.includes(0)) return null;
    result.push({
      name: item.name,
      mimeType: item.mimeType,
      size: bytes.length,
      dataBase64: item.dataBase64,
    });
  }
  return result;
}

function publicUser(user) {
  const result = user.toObject ? user.toObject() : { ...user };
  delete result.password;
  delete result.firebaseUid;
  delete result.githubId;
  delete result.googleId;
  return result;
}

function requestJson(url, { method = "GET", headers = {}, body } = {}) {
  return new Promise((resolve, reject) => {
    const request = https.request(
      url,
      { method, headers, timeout: 10000 },
      (response) => {
        let responseBody = "";
        response.setEncoding("utf8");
        response.on("data", (chunk) => {
          responseBody += chunk;
        });
        response.on("end", () => {
          try {
            resolve({
              statusCode: response.statusCode || 0,
              data: JSON.parse(responseBody),
            });
          } catch (error) {
            reject(new Error("OAuth sağlayıcısı geçersiz yanıt döndürdü."));
          }
        });
      },
    );
    request.on("timeout", () => {
      request.destroy(new Error("OAuth sağlayıcısı zamanında yanıt vermedi."));
    });
    request.on("error", reject);
    if (body) request.write(body);
    request.end();
  });
}

function providerUsername(base, providerId) {
  const normalized = base.toLowerCase().replace(/[^a-z0-9._]/g, ".");
  const safeBase = normalized.replace(/^\.+|\.+$/g, "").slice(0, 30);
  const suffix = providerId.replace(/[^a-z0-9]/gi, "").slice(-8).toLowerCase();
  return safeBase.length >= 3
    ? `${safeBase.slice(0, 21)}_${suffix}`
    : `user_${suffix}`;
}

async function createSocialUser({
  providerField,
  providerId,
  email,
  fullName,
  username,
  avatarUrl,
}) {
  const linkedUser = await User.findOne({ [providerField]: providerId });
  if (linkedUser) return linkedUser;

  const emailOwner = await User.findOne({ email });
  if (emailOwner) {
    const error = new Error(
      "Bu e-posta mevcut bir hesapta kayıtlı. Mevcut hesabınızla giriş yapın.",
    );
    error.status = 409;
    throw error;
  }

  const candidateUsername = username.toLowerCase().replace(/[^a-z0-9._]/g, ".");
  const accountUsername = candidateUsername.length >= 3 &&
      candidateUsername.length <= 30 &&
      !await User.exists({ username: candidateUsername })
    ? candidateUsername
    : providerUsername(username, providerId);
  if (await User.exists({ username: accountUsername })) {
    const error = new Error(
      "Kullanıcı adı başka bir hesapta kullanılıyor. Sağlayıcı hesabı bağlanamadı.",
    );
    error.status = 409;
    throw error;
  }

  return User.create({
    [providerField]: providerId,
    fullName: fullName.trim().slice(0, 80) || accountUsername,
    username: accountUsername,
    email,
    avatarUrl,
    githubUrl: providerField === "githubId"
      ? `https://github.com/${username}`
      : "",
  });
}

function createToken(user) {
  return jwt.sign(
    { userId: user._id.toString() },
    process.env.JWT_SECRET,
    { expiresIn: "7d" },
  );
}

function requireUser(req, res, next) {
  return auth(req, res, () => {
    User.findById(req.userId)
      .select("-password")
      .then((user) => {
        if (!user) {
          return res.status(401).json({ message: "Oturum geçersiz. Yeniden giriş yapın." });
        }
        req.buildlabUser = user;
        return next();
      })
      .catch(next);
  });
}

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

async function createNotification({ recipient, sender, type, message, relatedId }) {
  if (recipient.toString() === sender.toString()) return;
  const user = await User.findById(recipient).select("notificationPreferences").lean();
  if (!user) return;
  const preference = {
    follow: "follows",
    post_like: "likes",
    post_comment: "comments",
    project_like: "likes",
    project_comment: "comments",
    message: "messages",
  }[type];
  if (preference && user.notificationPreferences?.[preference] === false) return;
  await Notification.create({ recipient, sender, type, message, relatedId });
}

async function canReadPost(post, viewer) {
  const authorId = post.author?._id ?? post.author;
  if (!authorId) return false;
  if (authorId.toString() === viewer._id.toString()) return true;
  const author = await User.findById(authorId).select("isPrivateAccount blockedUsers");
  if (!author) return false;
  const blockedByViewer = (viewer.blockedUsers || []).some((id) =>
    id.equals(author._id),
  );
  const blockedByAuthor = (author.blockedUsers || []).some((id) =>
    id.equals(viewer._id),
  );
  if (blockedByViewer || blockedByAuthor) return false;
  const following = (viewer.following || []).some((id) =>
    id.equals(author._id),
  );
  if (author.isPrivateAccount && !following) return false;
  if (post.visibility === "private") return false;
  if (post.visibility === "followers" && !following) return false;
  return true;
}

async function canReadProject(project, viewer) {
  const ownerId = project.owner?._id ?? project.owner;
  if (!ownerId) return false;
  if (ownerId.toString() === viewer._id.toString()) return true;
  const owner = await User.findById(ownerId).select("blockedUsers");
  if (!owner) return false;
  const viewerBlockedOwner = (viewer.blockedUsers || []).some(
    (id) => id.toString() === owner._id.toString(),
  );
  const ownerBlockedViewer = (owner.blockedUsers || []).some(
    (id) => id.toString() === viewer._id.toString(),
  );
  return !viewerBlockedOwner && !ownerBlockedViewer;
}

async function hiddenUserIds(viewer) {
  const blockedByUsers = await User.find({ blockedUsers: viewer._id }).distinct("_id");
  return new Set(
    [...(viewer.blockedUsers || []), ...blockedByUsers].map((id) =>
      id.toString(),
    ),
  );
}

function hideBlockedComments(content, hiddenIds) {
  if (!Array.isArray(content.comments)) return content;
  content.comments = content.comments.filter((comment) => {
    const userId = comment.user?._id ?? comment.user;
    return userId && !hiddenIds.has(userId.toString());
  });
  return content;
}

app.get("/api/health", (_req, res) => {
  const connected = mongoose.connection.readyState === 1;
  return res.status(connected ? 200 : 503).json({
    status: connected ? "healthy" : "unavailable",
    database: connected ? "connected" : "disconnected",
    timestamp: new Date().toISOString(),
  });
});

app.post("/api/auth/register", async (req, res, next) => {
  const body = req.body || {};
  const fullName = typeof body.fullName === "string" ? body.fullName.trim() : "";
  const username = typeof body.username === "string"
    ? body.username.trim().replace(/^@/, "").toLowerCase()
    : "";
  const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
  const password = typeof body.password === "string" ? body.password : "";
  const role = body.role ?? "developer";
  const colorBlindMode = body.colorBlindMode ?? "none";
  const allowedRoles = ["student", "developer", "mentor"];
  const allowedColorBlindModes = ["none", "protanopia", "deuteranopia", "tritanopia"];
  const skills = body.skills ?? [];

  if (
    !isNonEmptyString(fullName, 80) ||
    !/^[a-z0-9._]{3,30}$/.test(username) ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
    password.length < 8 ||
    password.length > 128 ||
    !allowedRoles.includes(role) ||
    !allowedColorBlindModes.includes(colorBlindMode) ||
    !Array.isArray(skills) ||
    skills.length > 30 ||
    skills.some((skill) => !isNonEmptyString(skill, 50))
  ) {
    return res.status(400).json({ message: "Kayıt bilgilerini kontrol edin." });
  }

  try {
    const existing = await User.exists({ $or: [{ email }, { username }] });
    if (existing) {
      return res.status(409).json({ message: "Bu e-posta veya kullanıcı adı zaten kullanılıyor." });
    }

    const hashedPassword = await bcrypt.hash(password, 12);
    const user = await User.create({
      fullName,
      username,
      email,
      password: hashedPassword,
      role,
      skills: skills.map((skill) => skill.trim()),
      colorBlindMode,
    });

    return res.status(201).json({
      token: createToken(user),
      user: publicUser(user),
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/auth/github/device", async (_req, res, next) => {
  const clientId = process.env.GITHUB_CLIENT_ID;
  if (!isNonEmptyString(clientId, 255)) {
    return res.status(503).json({
      message: "GitHub OAuth için GITHUB_CLIENT_ID ortam değişkeni tanımlanmalıdır.",
    });
  }

  try {
    const response = await requestJson(
      "https://github.com/login/device/code",
      {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: new URLSearchParams({
          client_id: clientId,
          scope: "read:user user:email",
        }).toString(),
      },
    );
    const data = response.data;
    if (
      response.statusCode < 200 ||
      response.statusCode >= 300 ||
      typeof data.device_code !== "string" ||
      typeof data.user_code !== "string" ||
      typeof data.verification_uri !== "string"
    ) {
      return res.status(502).json({
        message: "GitHub OAuth isteği başlatılamadı.",
      });
    }
    return res.json({
      deviceCode: data.device_code,
      userCode: data.user_code,
      verificationUri: data.verification_uri,
      interval: data.interval,
      expiresIn: data.expires_in,
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/auth/github", async (req, res, next) => {
  const clientId = process.env.GITHUB_CLIENT_ID;
  const username = typeof req.body?.username === "string"
    ? req.body.username.trim()
    : "";
  const deviceCode = typeof req.body?.deviceCode === "string"
    ? req.body.deviceCode
    : "";
  if (
    !isNonEmptyString(clientId, 255) ||
    !/^[a-zA-Z0-9-]{1,39}$/.test(username) ||
    !isNonEmptyString(deviceCode, 512)
  ) {
    return res.status(400).json({
      message: "GitHub kullanıcı adı veya doğrulama isteği geçersiz.",
    });
  }

  try {
    const tokenResponse = await requestJson(
      "https://github.com/login/oauth/access_token",
      {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: new URLSearchParams({
          client_id: clientId,
          device_code: deviceCode,
          grant_type: "urn:ietf:params:oauth:grant-type:device_code",
        }).toString(),
      },
    );
    const tokenData = tokenResponse.data;
    if (tokenData.error === "authorization_pending" || tokenData.error === "slow_down") {
      return res.status(202).json({
        pending: true,
        slowDown: tokenData.error === "slow_down",
      });
    }
    if (tokenData.error) {
      return res.status(401).json({
        message: "GitHub yetkilendirmesi tamamlanmadı veya süresi doldu.",
      });
    }
    const accessToken = tokenData.access_token;
    if (typeof accessToken !== "string" || accessToken.length > 4096) {
      return res.status(502).json({
        message: "GitHub geçerli bir erişim doğrulaması döndürmedi.",
      });
    }

    const githubResponse = await requestJson("https://api.github.com/user", {
      headers: {
        Accept: "application/vnd.github+json",
        Authorization: `Bearer ${accessToken}`,
        "User-Agent": "BuildLab-Projesi",
        "X-GitHub-Api-Version": "2022-11-28",
      },
    });
    const githubUser = githubResponse.data;
    if (
      githubResponse.statusCode !== 200 ||
      !Number.isSafeInteger(githubUser.id) ||
      typeof githubUser.login !== "string" ||
      githubUser.login.toLowerCase() !== username.toLowerCase()
    ) {
      return res.status(401).json({
        message: "Doğrulanan GitHub hesabı girilen kullanıcı adıyla eşleşmiyor.",
      });
    }

    let user = await User.findOne({ githubId: String(githubUser.id) });
    if (!user) {
      const emailsResponse = await requestJson(
        "https://api.github.com/user/emails",
        {
          headers: {
            Accept: "application/vnd.github+json",
            Authorization: `Bearer ${accessToken}`,
            "User-Agent": "BuildLab-Projesi",
            "X-GitHub-Api-Version": "2022-11-28",
          },
        },
      );
      const emails = emailsResponse.data;
      const verifiedEmail = Array.isArray(emails)
        ? emails.find((item) => item.primary === true && item.verified === true) ||
          emails.find((item) => item.verified === true)
        : null;
      if (emailsResponse.statusCode !== 200 || !verifiedEmail?.email) {
        return res.status(400).json({
          message: "GitHub hesabında doğrulanmış bir e-posta bulunamadı.",
        });
      }

      user = await createSocialUser({
        providerField: "githubId",
        providerId: String(githubUser.id),
        email: verifiedEmail.email.toLowerCase(),
        fullName: typeof githubUser.name === "string"
          ? githubUser.name
          : githubUser.login,
        username: githubUser.login,
        avatarUrl: typeof githubUser.avatar_url === "string"
          ? githubUser.avatar_url
          : "",
      });
    }

    return res.json({
      token: createToken(user),
      user: publicUser(user),
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/auth/google", async (req, res, next) => {
  const clientId = process.env.GOOGLE_CLIENT_ID;
  const idToken = typeof req.body?.idToken === "string"
    ? req.body.idToken
    : "";
  if (!isNonEmptyString(clientId, 255)) {
    return res.status(503).json({
      message: "Google OAuth için GOOGLE_CLIENT_ID ortam değişkeni tanımlanmalıdır.",
    });
  }
  if (!isNonEmptyString(idToken, 16384)) {
    return res.status(400).json({
      message: "Google kimlik doğrulama belirteci eksik.",
    });
  }

  try {
    const response = await requestJson(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`,
    );
    const identity = response.data;
    if (
      response.statusCode !== 200 ||
      identity.aud !== clientId ||
      !["accounts.google.com", "https://accounts.google.com"].includes(identity.iss) ||
      !Number.isFinite(Number(identity.exp)) ||
      Number(identity.exp) <= Math.floor(Date.now() / 1000) ||
      identity.email_verified !== "true" ||
      typeof identity.sub !== "string" ||
      typeof identity.email !== "string" ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(identity.email)
    ) {
      return res.status(401).json({
        message: "Google kimliği doğrulanamadı.",
      });
    }

    const user = await createSocialUser({
      providerField: "googleId",
      providerId: identity.sub,
      email: identity.email.toLowerCase(),
      fullName: typeof identity.name === "string" ? identity.name : identity.email,
      username: identity.email.split("@")[0],
      avatarUrl: typeof identity.picture === "string" ? identity.picture : "",
    });
    return res.json({
      token: createToken(user),
      user: publicUser(user),
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/auth/login", async (req, res, next) => {
  const email = typeof req.body?.email === "string"
    ? req.body.email.trim().toLowerCase()
    : "";
  const password = typeof req.body?.password === "string" ? req.body.password : "";

  if (!email || !password) {
    return res.status(400).json({ message: "E-posta ve şifre gereklidir." });
  }

  try {
    const user = await User.findOne({ email }).select("+password");
    const passwordMatches = user?.password
      ? await bcrypt.compare(password, user.password)
      : false;
    if (!passwordMatches) {
      return res.status(401).json({ message: "E-posta veya şifre hatalı." });
    }

    return res.json({
      token: createToken(user),
      user: publicUser(user),
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users/me", requireUser, (req, res) => {
  return res.json(publicUser(req.buildlabUser));
});

app.get("/api/settings", requireUser, async (req, res, next) => {
  try {
    const settings = await User.findById(req.userId)
      .select("theme colorBlindMode fontSize highContrast isPrivateAccount notificationPreferences")
      .lean();
    if (!settings) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(settings);
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/settings/appearance", requireUser, async (req, res, next) => {
  const body = req.body || {};
  const updates = {};
  const themes = ["light", "dark", "system"];
  const palettes = ["none", "protanopia", "deuteranopia", "tritanopia"];
  const fontSizes = ["normal", "large", "xlarge"];

  if (body.theme !== undefined) {
    if (!themes.includes(body.theme)) {
      return res.status(400).json({ message: "Geçersiz tema seçimi." });
    }
    updates.theme = body.theme;
  }
  if (body.colorBlindMode !== undefined) {
    if (!palettes.includes(body.colorBlindMode)) {
      return res.status(400).json({ message: "Geçersiz renk körlüğü paleti." });
    }
    updates.colorBlindMode = body.colorBlindMode;
  }
  if (body.fontSize !== undefined) {
    if (!fontSizes.includes(body.fontSize)) {
      return res.status(400).json({ message: "Geçersiz yazı boyutu." });
    }
    updates.fontSize = body.fontSize;
  }
  if (body.highContrast !== undefined) {
    if (typeof body.highContrast !== "boolean") {
      return res.status(400).json({ message: "highContrast true veya false olmalıdır." });
    }
    updates.highContrast = body.highContrast;
  }
  if (Object.keys(updates).length === 0) {
    return res.status(400).json({ message: "Güncellenecek görünüm tercihi gönderin." });
  }

  try {
    const settings = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true, select: "theme colorBlindMode fontSize highContrast" },
    ).lean();
    if (!settings) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(settings);
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/settings/preferences", requireUser, async (req, res, next) => {
  const body = req.body || {};
  const updates = {};
  const notificationKeys = [
    "likes",
    "comments",
    "follows",
    "labInvites",
    "messages",
  ];

  if (body.isPrivateAccount !== undefined) {
    if (typeof body.isPrivateAccount !== "boolean") {
      return res.status(400).json({ message: "isPrivateAccount true veya false olmalıdır." });
    }
    updates.isPrivateAccount = body.isPrivateAccount;
  }
  if (body.notificationPreferences !== undefined) {
    const preferences = body.notificationPreferences;
    if (!preferences || typeof preferences !== "object" || Array.isArray(preferences)) {
      return res.status(400).json({ message: "Bildirim tercihleri geçersiz." });
    }
    for (const [key, value] of Object.entries(preferences)) {
      if (!notificationKeys.includes(key) || typeof value !== "boolean") {
        return res.status(400).json({ message: "Bildirim tercihleri true veya false olmalıdır." });
      }
      updates[`notificationPreferences.${key}`] = value;
    }
  }
  if (Object.keys(updates).length === 0) {
    return res.status(400).json({ message: "Güncellenecek tercih gönderin." });
  }

  try {
    const settings = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true, select: "isPrivateAccount notificationPreferences" },
    ).lean();
    if (!settings) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(settings);
  } catch (error) {
    return next(error);
  }
});

app.put("/api/settings/password", requireUser, async (req, res, next) => {
  const currentPassword = typeof req.body?.currentPassword === "string"
    ? req.body.currentPassword
    : "";
  const newPassword = typeof req.body?.newPassword === "string"
    ? req.body.newPassword
    : "";
  if (!currentPassword || newPassword.length < 8 || newPassword.length > 128) {
    return res.status(400).json({ message: "Mevcut şifreyi ve en az 8 karakterli yeni şifreyi girin." });
  }

  try {
    const user = await User.findById(req.userId).select("+password");
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    if (!await bcrypt.compare(currentPassword, user.password)) {
      return res.status(401).json({ message: "Mevcut şifre hatalı." });
    }
    user.password = await bcrypt.hash(newPassword, 12);
    await user.save();
    return res.status(204).end();
  } catch (error) {
    return next(error);
  }
});

app.delete("/api/settings/account", requireUser, async (req, res, next) => {
  const password = typeof req.body?.password === "string" ? req.body.password : "";

  try {
    const user = await User.findById(req.userId).select("+password");
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    if (user.password && (
      !password || !await bcrypt.compare(password, user.password)
    )) {
      return res.status(401).json({ message: "Şifre hatalı." });
    }
    if (!user.password && !user.googleId && !user.githubId) {
      return res.status(401).json({ message: "Hesap doğrulanamadı." });
    }
    const avatarUrl = user.avatarUrl;
    await User.updateMany(
      { _id: { $ne: user._id } },
      { $pull: { followers: user._id, following: user._id, blockedUsers: user._id } },
    );
    await Promise.all([
      Post.deleteMany({ author: user._id }),
      Post.updateMany(
        {},
        { $pull: { likes: user._id, comments: { user: user._id } } },
      ),
      Project.deleteMany({ owner: user._id }),
      Project.updateMany(
        {},
        {
          $pull: {
            collaborators: user._id,
            comments: { user: user._id },
            tasks: { $or: [{ assignedTo: user._id }, { createdBy: user._id }] },
          },
        },
      ),
      Message.deleteMany({
        $or: [{ sender: user._id }, { receiver: user._id }],
      }),
      Notification.deleteMany({
        $or: [{ recipient: user._id }, { sender: user._id }],
      }),
      Report.deleteMany({
        $or: [
          { reporter: user._id },
          { targetType: "user", targetId: user._id },
        ],
      }),
    ]);
    await User.deleteOne({ _id: user._id });
    if (typeof avatarUrl === "string" &&
        avatarUrl.startsWith("/uploads/avatars/")) {
      const avatarPath = path.join(avatarDirectory, path.basename(avatarUrl));
      await fs.promises.unlink(avatarPath).catch((error) => {
        if (error.code !== "ENOENT") {
          console.error("Hesap silinirken profil fotoğrafı temizlenemedi:", error);
        }
      });
    }
    return res.status(204).end();
  } catch (error) {
    return next(error);
  }
});

app.post(
  "/api/users/me/avatar",
  requireUser,
  avatarUpload.single("avatar"),
  async (req, res, next) => {
    const file = req.file;
    if (!file) {
      return res.status(400).json({
        message: "JPEG, PNG veya WebP profil fotoğrafı seçin.",
      });
    }

    const signatures = {
      "image/jpeg": file.buffer.subarray(0, 3).toString("hex") === "ffd8ff",
      "image/png": file.buffer.subarray(0, 8).toString("hex") ===
        "89504e470d0a1a0a",
      "image/webp": file.buffer.subarray(0, 4).toString() === "RIFF" &&
        file.buffer.subarray(8, 12).toString() === "WEBP",
    };
    if (!signatures[file.mimetype]) {
      return res.status(400).json({ message: "Seçilen dosya geçerli bir görsel değil." });
    }

    const extensions = {
      "image/jpeg": ".jpg",
      "image/png": ".png",
      "image/webp": ".webp",
    };
    const filename = `${randomUUID()}${extensions[file.mimetype]}`;
    const destination = path.join(avatarDirectory, filename);
    let avatarSaved = false;
    try {
      await fs.promises.mkdir(avatarDirectory, { recursive: true });
      await fs.promises.writeFile(destination, file.buffer, { flag: "wx" });
      const user = await User.findByIdAndUpdate(
        req.userId,
        { avatarUrl: `/uploads/avatars/${filename}` },
        { new: true, select: "-password" },
      );
      if (!user) {
        await fs.promises.unlink(destination);
        return res.status(404).json({ message: "Kullanıcı bulunamadı." });
      }
      avatarSaved = true;

      const previousAvatar = req.buildlabUser.avatarUrl;
      if (typeof previousAvatar === "string" &&
          previousAvatar.startsWith("/uploads/avatars/")) {
        const oldPath = path.join(avatarDirectory, path.basename(previousAvatar));
        if (oldPath !== destination) {
          await fs.promises.unlink(oldPath).catch((error) => {
            if (error.code !== "ENOENT") {
              console.error("Eski profil fotoğrafı temizlenemedi:", error);
            }
          });
        }
      }
      return res.json(publicUser(user));
    } catch (error) {
      if (!avatarSaved) {
        await fs.promises.unlink(destination).catch((cleanupError) => {
          if (cleanupError.code !== "ENOENT") {
            console.error("Yüklenen profil fotoğrafı temizlenemedi:", cleanupError);
          }
        });
      }
      return next(error);
    }
  },
);

app.put("/api/users/profile", requireUser, async (req, res, next) => {
  const body = req.body || {};
  const updates = {};
  const textFields = {
    fullName: 80,
    title: 80,
    bio: 300,
    githubUrl: 500,
    linkedinUrl: 500,
    phone: 40,
    portfolioUrl: 500,
  };
  for (const [field, maxLength] of Object.entries(textFields)) {
    if (body[field] !== undefined) {
      if (typeof body[field] !== "string" || body[field].trim().length > maxLength) {
        return res.status(400).json({ message: `Profil alanı geçersiz: ${field}.` });
      }
      if (field === "fullName" && !body[field].trim()) {
        return res.status(400).json({ message: "Ad soyad boş bırakılamaz." });
      }
      updates[field] = body[field].trim();
    }
  }
  if (body.skills !== undefined) {
    if (
      !Array.isArray(body.skills) ||
      body.skills.length > 30 ||
      body.skills.some((skill) => !isNonEmptyString(skill, 50))
    ) {
      return res.status(400).json({ message: "Yetenek listesi geçersiz." });
    }
    updates.skills = body.skills.map((skill) => skill.trim());
  }
  if (Object.keys(updates).length === 0) {
    return res.status(400).json({ message: "Güncellenecek profil alanı gönderin." });
  }

  try {
    const user = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true, select: "-password" },
    );
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(publicUser(user));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users/me/social", requireUser, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId)
      .select("followers following")
      .populate("followers", "fullName username avatarUrl role")
      .populate("following", "fullName username avatarUrl role")
      .lean();
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json({
      followers: user.followers || [],
      following: user.following || [],
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users/me/blocked", requireUser, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId)
      .select("blockedUsers")
      .populate("blockedUsers", "fullName username avatarUrl role")
      .lean();
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(user.blockedUsers || []);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users", requireUser, async (req, res, next) => {
  try {
    const me = await User.findById(req.userId)
      .select("blockedUsers following")
      .lean();
    const blockedIds = (me?.blockedUsers || []).map((id) => id.toString());
    const query = {
      _id: { $nin: [req.userId, ...blockedIds] },
      blockedUsers: { $ne: req.userId },
      $and: [
        {
          $or: [
            { isPrivateAccount: { $ne: true } },
            { _id: { $in: me?.following || [] } },
          ],
        },
      ],
    };
    if (typeof req.query.skill === "string" && req.query.skill.trim()) {
      query.skills = { $regex: escapeRegex(req.query.skill.trim()), $options: "i" };
    }
    if (typeof req.query.search === "string" && req.query.search.trim()) {
      const search = escapeRegex(req.query.search.trim());
      query.$and.push({
        $or: [
          { fullName: { $regex: search, $options: "i" } },
          { username: { $regex: search, $options: "i" } },
        ],
      });
    }
    const users = await User.find(query)
      .select("fullName username role skills bio avatarUrl followers")
      .sort({ points: -1, createdAt: -1 })
      .limit(100)
      .lean();
    return res.json(users.map((user) => ({
      ...user,
      followed: (user.followers || []).some((id) => id.equals(req.userId)),
      followers: undefined,
    })));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users/:id", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(404).json({ message: "Kullanıcı bulunamadı." });
  }

  try {
    const user = await User.findById(req.params.id)
      .select("fullName username role title skills bio avatarUrl githubUrl portfolioUrl followers following isPrivateAccount")
      .populate("followers", "fullName username avatarUrl role")
      .populate("following", "fullName username avatarUrl role")
      .lean();
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    const isBlocked = await User.exists({
      $or: [
        { _id: req.userId, blockedUsers: user._id },
        { _id: user._id, blockedUsers: req.userId },
      ],
    });
    if (isBlocked) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    const isSelf = user._id.equals(req.userId);
    const followed = (user.followers || []).some((follower) => follower._id.equals(req.userId));
    if (
      user.isPrivateAccount &&
      !isSelf &&
      !followed
    ) {
      return res.status(403).json({ message: "Bu profil gizli." });
    }
    return res.json({
      ...user,
      isSelf,
      followed,
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/users/:id/block", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id) || req.params.id === req.userId) {
    return res.status(400).json({ message: "Geçerli başka bir kullanıcı seçin." });
  }
  if (typeof req.body?.blocked !== "boolean") {
    return res.status(400).json({ message: "blocked alanı true veya false olmalıdır." });
  }

  try {
    const target = await User.findById(req.params.id).select("_id");
    if (!target) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    if (req.body.blocked) {
      await Promise.all([
        User.updateOne(
          { _id: req.userId },
          {
            $addToSet: { blockedUsers: target._id },
            $pull: { followers: target._id, following: target._id },
          },
        ),
        User.updateOne(
          { _id: target._id },
          { $pull: { followers: req.userId, following: req.userId } },
        ),
      ]);
    } else {
      await User.updateOne(
        { _id: req.userId },
        { $pull: { blockedUsers: target._id } },
      );
    }
    return res.json({ blocked: req.body.blocked });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/users/:id/follow", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id) || req.params.id === req.userId) {
    return res.status(400).json({ message: "Kendi hesabınızı takip edemezsiniz." });
  }
  if (req.body?.followed !== undefined && typeof req.body.followed !== "boolean") {
    return res.status(400).json({ message: "followed alanı true veya false olmalıdır." });
  }

  try {
    const [target, currentUser] = await Promise.all([
      User.findById(req.params.id).select("followers blockedUsers"),
      User.findById(req.userId).select("following blockedUsers"),
    ]);
    if (!target || !currentUser) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    const blockedByCurrent = (currentUser.blockedUsers || []).some((id) => id.equals(target._id));
    const blockedByTarget = (target.blockedUsers || []).some((id) => id.equals(currentUser._id));
    if (blockedByCurrent || blockedByTarget) {
      return res.status(403).json({ message: "Engelleme nedeniyle bu kullanıcıyı takip edemezsiniz." });
    }

    const alreadyFollowing = (currentUser.following || []).some((id) => id.equals(target._id));
    const followed = req.body?.followed ?? !alreadyFollowing;
    if (followed !== alreadyFollowing) {
      const operation = followed ? "$addToSet" : "$pull";
      await Promise.all([
        User.updateOne({ _id: currentUser._id }, { [operation]: { following: target._id } }),
        User.updateOne({ _id: target._id }, { [operation]: { followers: currentUser._id } }),
      ]);
    }

    const updatedTarget = await User.findById(target._id).select("followers").lean();
    if (followed && !alreadyFollowing) {
      await createNotification({
        recipient: target._id,
        sender: currentUser._id,
        type: "follow",
        message: "sizi takip etmeye başladı",
      });
    }
    return res.json({
      followed,
      followersCount: updatedTarget.followers?.length || 0,
    });
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/auth/accessibility/:id", requireUser, async (req, res, next) => {
  const allowed = ["none", "protanopia", "deuteranopia", "tritanopia"];
  if (req.params.id !== req.userId) {
    return res.status(403).json({ message: "Yalnızca kendi erişilebilirlik ayarlarınızı değiştirebilirsiniz." });
  }
  if (!allowed.includes(req.body?.colorBlindMode)) {
    return res.status(400).json({ message: "Geçersiz renk körlüğü paleti." });
  }

  try {
    const user = await User.findByIdAndUpdate(
      req.userId,
      { colorBlindMode: req.body.colorBlindMode },
      { new: true, runValidators: true, select: "-password" },
    );
    if (!user) {
      return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    }
    return res.json(publicUser(user));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/careers", requireUser, async (_req, res, next) => {
  try {
    const careers = await Career.find()
      .select("title slug description company location employmentType requiredSkills skills roadmap icon")
      .sort({ title: 1 })
      .limit(100)
      .lean();
    return res.json(careers);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/careers/:idOrSlug", requireUser, async (req, res, next) => {
  try {
    const selector = mongoose.isValidObjectId(req.params.idOrSlug)
      ? { _id: req.params.idOrSlug }
      : { slug: req.params.idOrSlug.toLowerCase() };
    const career = await Career.findOne(selector).lean();
    if (!career) return res.status(404).json({ message: "Kariyer alanı bulunamadı." });
    const events = await Event.find({ careerId: career._id }).sort({ startDate: 1 }).lean();
    return res.json({ career, events });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/careers/:id/events", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(400).json({ message: "Geçerli bir kariyer kimliği gereklidir." });
  }
  try {
    const events = await Event.find({ careerId: req.params.id })
      .sort({ startDate: 1 })
      .lean();
    return res.json(events);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/posts", requireUser, async (req, res, next) => {
  try {
    const following = req.buildlabUser.following || [];
    const [blockedByUsers, privateUsers] = await Promise.all([
      User.find({ blockedUsers: req.userId }).distinct("_id"),
      User.find({
        isPrivateAccount: true,
        _id: { $nin: [req.userId, ...following] },
      }).distinct("_id"),
    ]);
    const posts = await Post.find({
      author: {
        $nin: [
          ...req.buildlabUser.blockedUsers,
          ...blockedByUsers,
          ...privateUsers,
        ],
      },
      $or: [
        { author: req.userId },
        { author: { $in: following }, visibility: "followers" },
        { visibility: "public" },
      ],
    })
      .populate("author", "fullName username title avatarUrl")
      .populate("comments.user", "fullName username avatarUrl")
      .sort({ createdAt: -1 })
      .limit(100)
      .lean();
    const hiddenIds = new Set(
      [...req.buildlabUser.blockedUsers, ...blockedByUsers].map((id) =>
        id.toString(),
      ),
    );
    return res.json(posts.map((post) => ({
      ...hideBlockedComments(post, hiddenIds),
      isLiked: post.likes.some((id) => id.toString() === req.userId),
    })));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/posts/:id", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(400).json({ message: "Geçerli bir gönderi seçin." });
  }
  try {
    const post = await Post.findById(req.params.id)
      .populate("author", "fullName username title avatarUrl isPrivateAccount")
      .populate("comments.user", "fullName username avatarUrl")
      .lean();
    if (!post || !post.author) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    if (!await canReadPost(post, req.buildlabUser)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    hideBlockedComments(post, await hiddenUserIds(req.buildlabUser));
    return res.json({
      ...post,
      isLiked: post.likes.some((id) => id.toString() === req.userId),
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts", requireUser, async (req, res, next) => {
  const content = typeof req.body?.content === "string" ? req.body.content.trim() : "";
  const tags = req.body?.tags ?? [];
  const visibility = req.body?.visibility ?? "public";
  const attachments = parseAttachments(req.body?.attachments);
  if (
    !isNonEmptyString(content, 3000) ||
    !Array.isArray(tags) ||
    tags.length > 10 ||
    tags.some((tag) => !isNonEmptyString(tag, 40)) ||
    !["public", "followers", "private"].includes(visibility) ||
    attachments === null
  ) {
    return res.status(400).json({ message: "Gönderi içeriğini ve etiketleri kontrol edin." });
  }
  try {
    const post = await Post.create({
      author: req.userId,
      content,
      visibility,
      tags: tags.map((tag) => tag.trim().replace(/^#/, "")),
      attachments,
    });
    await post.populate("author", "fullName username title avatarUrl");
    return res.status(201).json(post);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts/:id/like", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(400).json({ message: "Geçerli bir gönderi seçin." });
  }
  if (typeof req.body?.liked !== "boolean") {
    return res.status(400).json({ message: "liked alanı true veya false olmalıdır." });
  }
  try {
    const post = await Post.findById(req.params.id);
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    if (!await canReadPost(post, req.buildlabUser)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    const alreadyLiked = post.likes.some((id) => id.equals(req.userId));
    if (alreadyLiked !== req.body.liked) {
      await Post.updateOne(
        { _id: post._id },
        req.body.liked
          ? { $addToSet: { likes: req.userId } }
          : { $pull: { likes: req.userId } },
      );
    }
    if (req.body.liked && !alreadyLiked) {
      await createNotification({
        recipient: post.author,
        sender: req.userId,
        type: "post_like",
        message: "gönderinizi beğendi",
        relatedId: post._id,
      });
    }
    const likesCount = await Post.countDocuments({
      _id: post._id,
      likes: req.userId,
    });
    const updated = await Post.findById(post._id).select("likes").lean();
    return res.json({
      liked: req.body.liked,
      likesCount: updated.likes.length,
      isLiked: likesCount === 1,
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts/:id/comments", requireUser, async (req, res, next) => {
  const text = typeof req.body?.text === "string" ? req.body.text.trim() : "";
  if (!mongoose.isValidObjectId(req.params.id) || !isNonEmptyString(text, 1000)) {
    return res.status(400).json({ message: "Gönderi ve yorum bilgisini kontrol edin." });
  }
  try {
    const existingPost = await Post.findById(req.params.id);
    if (!existingPost) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    if (!await canReadPost(existingPost, req.buildlabUser)) {
      return res.status(404).json({ message: "Gönderi bulunamadı." });
    }
    const post = await Post.findByIdAndUpdate(
      existingPost._id,
      { $push: { comments: { user: req.userId, text } } },
      { new: true },
    );
    if (!post) return res.status(404).json({ message: "Gönderi bulunamadı." });
    await createNotification({
      recipient: post.author,
      sender: req.userId,
      type: "post_comment",
      message: "gönderinize yorum yaptı",
      relatedId: post._id,
    });
    await post.populate("comments.user", "fullName username avatarUrl");
    return res.status(201).json(post.comments[post.comments.length - 1]);
  } catch (error) {
    return next(error);
  }
});

app.delete(
  "/api/posts/:id/comments/:commentId",
  requireUser,
  async (req, res, next) => {
    if (
      !mongoose.isValidObjectId(req.params.id) ||
      !mongoose.isValidObjectId(req.params.commentId)
    ) {
      return res.status(400).json({ message: "Geçerli bir yorum seçin." });
    }
    try {
      const post = await Post.findById(req.params.id);
      if (!post || !await canReadPost(post, req.buildlabUser)) {
        return res.status(404).json({ message: "Gönderi bulunamadı." });
      }
      const comment = post.comments.id(req.params.commentId);
      if (!comment) return res.status(404).json({ message: "Yorum bulunamadı." });
      if (comment.user.toString() !== req.userId) {
        return res.status(403).json({ message: "Yalnızca kendi yorumunuzu silebilirsiniz." });
      }
      comment.deleteOne();
      await post.save();
      return res.status(204).end();
    } catch (error) {
      return next(error);
    }
  },
);

app.get("/api/projects", requireUser, async (req, res, next) => {
  try {
    const hiddenIds = await hiddenUserIds(req.buildlabUser);
    const query = { owner: { $nin: [...hiddenIds] } };
    if (typeof req.query.search === "string" && req.query.search.trim()) {
      const search = escapeRegex(req.query.search.trim());
      query.$or = [
        { title: { $regex: search, $options: "i" } },
        { description: { $regex: search, $options: "i" } },
        { techStack: { $regex: search, $options: "i" } },
      ];
    }
    const projects = await Project.find(query)
      .populate("owner", "fullName username title avatarUrl")
      .sort({ createdAt: -1 })
      .limit(100)
      .lean();
    return res.json(projects.map((project) => hideBlockedComments(project, hiddenIds)));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/projects/:id", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(400).json({ message: "Geçerli bir proje seçin." });
  }
  try {
    const project = await Project.findById(req.params.id)
      .populate("owner", "fullName username title avatarUrl")
      .populate("comments.user", "fullName username avatarUrl")
      .lean();
    if (!project) {
      return res.status(404).json({ message: "Proje bulunamadı." });
    }
    if (!await canReadProject(project, req.buildlabUser)) {
      return res.status(404).json({ message: "Proje bulunamadı." });
    }
    const hiddenIds = await hiddenUserIds(req.buildlabUser);
    hideBlockedComments(project, hiddenIds);
    project.isLiked = project.likes.some(
      (id) => id.toString() === req.userId,
    );
    return res.json(project);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/projects/:id/like", requireUser, async (req, res, next) => {
  if (
    !mongoose.isValidObjectId(req.params.id) ||
    typeof req.body?.liked !== "boolean"
  ) {
    return res.status(400).json({ message: "Proje ve beğeni bilgisini kontrol edin." });
  }
  try {
    const project = await Project.findById(req.params.id);
    if (!project) return res.status(404).json({ message: "Proje bulunamadı." });
    if (!await canReadProject(project, req.buildlabUser)) {
      return res.status(404).json({ message: "Proje bulunamadı." });
    }
    const alreadyLiked = project.likes.some((id) => id.equals(req.userId));
    if (req.body.liked && !alreadyLiked) {
      project.likes.addToSet(req.userId);
      await createNotification({
        recipient: project.owner,
        sender: req.userId,
        type: "project_like",
        message: "projenizi beğendi",
        relatedId: project._id,
      });
    } else if (!req.body.liked && alreadyLiked) {
      project.likes.pull(req.userId);
    }
    await project.save();
    return res.json({
      isLiked: req.body.liked,
      likesCount: project.likes.length,
    });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/projects/:id/comments", requireUser, async (req, res, next) => {
  const text = typeof req.body?.text === "string" ? req.body.text.trim() : "";
  if (
    !mongoose.isValidObjectId(req.params.id) ||
    !isNonEmptyString(text, 1000)
  ) {
    return res.status(400).json({ message: "Proje ve yorum bilgisini kontrol edin." });
  }
  try {
    const project = await Project.findById(req.params.id);
    if (!project) return res.status(404).json({ message: "Proje bulunamadı." });
    if (!await canReadProject(project, req.buildlabUser)) {
      return res.status(404).json({ message: "Proje bulunamadı." });
    }
    project.comments.push({ user: req.userId, text });
    await project.save();
    await createNotification({
      recipient: project.owner,
      sender: req.userId,
      type: "project_comment",
      message: "projenize yorum yaptı",
      relatedId: project._id,
    });
    await project.populate("comments.user", "fullName username avatarUrl");
    return res.status(201).json(project.comments[project.comments.length - 1]);
  } catch (error) {
    return next(error);
  }
});

app.delete(
  "/api/projects/:id/comments/:commentId",
  requireUser,
  async (req, res, next) => {
    if (
      !mongoose.isValidObjectId(req.params.id) ||
      !mongoose.isValidObjectId(req.params.commentId)
    ) {
      return res.status(400).json({ message: "Geçerli bir yorum seçin." });
    }
    try {
      const project = await Project.findById(req.params.id);
      if (!project || !await canReadProject(project, req.buildlabUser)) {
        return res.status(404).json({ message: "Proje bulunamadı." });
      }
      const comment = project.comments.id(req.params.commentId);
      if (!comment) return res.status(404).json({ message: "Yorum bulunamadı." });
      if (comment.user.toString() !== req.userId) {
        return res.status(403).json({ message: "Yalnızca kendi yorumunuzu silebilirsiniz." });
      }
      comment.deleteOne();
      await project.save();
      return res.status(204).end();
    } catch (error) {
      return next(error);
    }
  },
);

app.post("/api/projects", requireUser, async (req, res, next) => {
  const { title, description } = req.body || {};
  const techStack = req.body?.techStack ?? [];
  const attachments = parseAttachments(req.body?.attachments);
  const repoUrl = typeof req.body?.repoUrl === "string" ? req.body.repoUrl.trim() : "";
  if (
    !isNonEmptyString(title, 100) ||
    !isNonEmptyString(description, 2000) ||
    !Array.isArray(techStack) ||
    techStack.length > 15 ||
    techStack.some((skill) => !isNonEmptyString(skill, 40)) ||
    attachments === null
  ) {
    return res.status(400).json({ message: "Proje bilgilerini kontrol edin." });
  }
  if (repoUrl) {
    let url;
    try {
      url = new URL(repoUrl);
    } catch {
      return res.status(400).json({ message: "Geçerli bir https proje bağlantısı girin." });
    }
    if (url.protocol !== "https:" || !["github.com", "www.github.com"].includes(url.hostname)) {
      return res.status(400).json({ message: "Yalnızca GitHub HTTPS bağlantıları kabul edilir." });
    }
  }
  try {
    const project = await Project.create({
      owner: req.userId,
      title: title.trim(),
      description: description.trim(),
      repoUrl,
      techStack: techStack.map((skill) => skill.trim()),
      attachments,
    });
    await project.populate("owner", "fullName username title avatarUrl");
    return res.status(201).json(project);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/messages", requireUser, async (req, res, next) => {
  try {
    const messages = await Message.find({
      $or: [{ sender: req.userId }, { receiver: req.userId }],
    })
      .populate("sender", "fullName username title avatarUrl")
      .populate("receiver", "fullName username title avatarUrl")
      .sort({ createdAt: -1 })
      .limit(500)
      .lean();
    return res.json(messages);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/messages/:userId", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.userId) || req.params.userId === req.userId) {
    return res.status(400).json({ message: "Geçerli bir kullanıcı seçin." });
  }
  try {
    const otherUser = await User.findById(req.params.userId).select("blockedUsers");
    if (!otherUser) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    if (
      req.buildlabUser.blockedUsers.some((id) => id.equals(otherUser._id)) ||
      otherUser.blockedUsers.some((id) => id.equals(req.buildlabUser._id))
    ) {
      return res.status(403).json({ message: "Engelleme nedeniyle sohbet açılamıyor." });
    }
    const messages = await Message.find({
      $or: [
        { sender: req.userId, receiver: otherUser._id },
        { sender: otherUser._id, receiver: req.userId },
      ],
    })
      .populate("sender", "fullName username title avatarUrl")
      .sort({ createdAt: 1 })
      .limit(500)
      .lean();
    await Message.updateMany(
      { sender: otherUser._id, receiver: req.userId, isRead: false },
      { isRead: true },
    );
    return res.json(messages);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/messages/:userId", requireUser, async (req, res, next) => {
  const content = typeof req.body?.content === "string" ? req.body.content.trim() : "";
  if (
    !mongoose.isValidObjectId(req.params.userId) ||
    req.params.userId === req.userId ||
    !isNonEmptyString(content, 2000)
  ) {
    return res.status(400).json({ message: "Alıcı ve mesaj bilgisini kontrol edin." });
  }
  try {
    const receiver = await User.findById(req.params.userId).select("blockedUsers");
    if (!receiver) return res.status(404).json({ message: "Kullanıcı bulunamadı." });
    if (
      req.buildlabUser.blockedUsers.some((id) => id.equals(receiver._id)) ||
      receiver.blockedUsers.some((id) => id.equals(req.buildlabUser._id))
    ) {
      return res.status(403).json({ message: "Engelleme nedeniyle mesaj gönderilemiyor." });
    }
    const message = await Message.create({
      sender: req.userId,
      receiver: receiver._id,
      content,
    });
    await message.populate("sender", "fullName username title avatarUrl");
    await createNotification({
      recipient: receiver._id,
      sender: req.userId,
      type: "message",
      message: "size bir mesaj gönderdi",
      relatedId: message._id,
    });
    return res.status(201).json(message);
  } catch (error) {
    return next(error);
  }
});

app.delete("/api/messages/:id", requireUser, async (req, res, next) => {
  if (!mongoose.isValidObjectId(req.params.id)) {
    return res.status(400).json({ message: "Geçerli bir mesaj seçin." });
  }
  try {
    const message = await Message.findById(req.params.id);
    if (!message) return res.status(404).json({ message: "Mesaj bulunamadı." });
    if (message.sender.toString() !== req.userId) {
      return res.status(403).json({ message: "Yalnızca kendi mesajınızı geri alabilirsiniz." });
    }
    await Message.deleteOne({ _id: message._id, sender: req.userId });
    return res.status(204).end();
  } catch (error) {
    return next(error);
  }
});

app.get("/api/notifications", requireUser, async (req, res, next) => {
  try {
    const notifications = await Notification.find({ recipient: req.userId })
      .populate("sender", "fullName username title avatarUrl")
      .sort({ createdAt: -1 })
      .limit(100)
      .lean();
    return res.json(notifications);
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/notifications/read", requireUser, async (req, res, next) => {
  try {
    const result = await Notification.updateMany(
      { recipient: req.userId, isRead: false },
      { isRead: true },
    );
    return res.json({ updatedCount: result.modifiedCount });
  } catch (error) {
    return next(error);
  }
});

app.post("/api/reports", requireUser, async (req, res, next) => {
  const { targetType, targetId, reason } = req.body || {};
  const details = typeof req.body?.details === "string" ? req.body.details.trim() : "";
  if (
    !["user", "post", "project", "comment"].includes(targetType) ||
    !mongoose.isValidObjectId(targetId) ||
    !isNonEmptyString(reason, 100) ||
    details.length > 1000
  ) {
    return res.status(400).json({ message: "Şikâyet bilgilerini kontrol edin." });
  }
  try {
    let target;
    if (targetType === "comment") {
      const [post, project] = await Promise.all([
        Post.exists({ "comments._id": targetId }),
        Project.exists({ "comments._id": targetId }),
      ]);
      target = post || project ? { _id: targetId } : null;
    } else {
      const targetModel = { user: User, post: Post, project: Project }[targetType];
      target = await targetModel.findById(targetId).select("_id");
    }
    if (!target) return res.status(404).json({ message: "Şikâyet edilen içerik bulunamadı." });
    const report = await Report.create({
      reporter: req.userId,
      targetType,
      targetId: target._id,
      reason: reason.trim(),
      details,
    });
    return res.status(201).json({ id: report._id, status: report.status });
  } catch (error) {
    return next(error);
  }
});

app.use((error, _req, res, _next) => {
  if (error instanceof multer.MulterError) {
    const message = error.code === "LIMIT_FILE_SIZE"
      ? "Profil fotoğrafı 3 MB sınırını aşamaz."
      : "Dosya yükleme isteği geçersiz.";
    return res.status(400).json({ message });
  }
  if (error.code === 11000) {
    return res.status(409).json({ message: "Bu e-posta veya kullanıcı adı zaten kullanılıyor." });
  }
  if (error.status === 409) {
    return res.status(409).json({ message: error.message });
  }
  console.error("API isteği başarısız oldu:", error.message);
  return res.status(500).json({ message: "Sunucu isteği tamamlayamadı." });
});

async function startServer() {
  if (!process.env.MONGODB_URI) {
    throw new Error("MONGODB_URI ortam değişkeni tanımlanmalıdır.");
  }
  if (
    !process.env.JWT_SECRET ||
    Buffer.byteLength(process.env.JWT_SECRET) < 32 ||
    process.env.JWT_SECRET.startsWith("<")
  ) {
    throw new Error("JWT_SECRET en az 32 baytlık benzersiz bir sır olmalıdır.");
  }
  const port = Number(process.env.PORT || 5000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error("PORT 1-65535 arasında geçerli bir sayı olmalıdır.");
  }

  await mongoose.connect(process.env.MONGODB_URI);
  return app.listen(port, "0.0.0.0", () => {
    console.log(`BuildLab API ${port} portunda hazır.`);
  });
}

if (require.main === module) {
  startServer().catch((error) => {
    console.error("API başlatılamadı:", error.message);
    process.exitCode = 1;
  });
}

module.exports = { app, startServer };
