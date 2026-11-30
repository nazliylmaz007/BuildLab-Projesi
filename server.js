require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");
const compression = require("compression");
const cors = require("cors");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");
const multer = require("multer");
const auth = require("./middleware/auth");
const Career = require("./models/Career");
const Event = require("./models/Event");
const Message = require("./models/Message");
const Notification = require("./models/Notification");
const Post = require("./models/Post");
const Project = require("./models/Project");
const User = require("./models/User");

const app = express();
const PORT = process.env.PORT || 5000;
const TASK_STATUSES = ["todo", "in_progress", "done"];
const notificationPreferenceByType = {
  follow: "follows",
  project_like: "likes",
  post_like: "likes",
  project_comment: "comments",
  post_comment: "comments",
  project_join: "labInvites"
};
const uploadsDirectory = path.join(__dirname, "uploads");
const avatarsDirectory = path.join(uploadsDirectory, "avatars");
const postsDirectory = path.join(uploadsDirectory, "posts");
const projectsDirectory = path.join(uploadsDirectory, "projects");
const cvsDirectory = path.join(uploadsDirectory, "cvs");

fs.mkdirSync(avatarsDirectory, { recursive: true });
fs.mkdirSync(postsDirectory, { recursive: true });
fs.mkdirSync(projectsDirectory, { recursive: true });
fs.mkdirSync(cvsDirectory, { recursive: true });

const avatarExtensions = {
  "image/jpeg": ".jpg",
  "image/png": ".png",
  "image/webp": ".webp"
};
function createImageUpload(destination) {
  return multer({
    storage: multer.diskStorage({
      destination,
      filename: (req, file, callback) => {
        const filename = `${Date.now()}-${crypto.randomBytes(16).toString("hex")}${avatarExtensions[file.mimetype]}`;
        callback(null, filename);
      }
    }),
    limits: {
      fileSize: 5 * 1024 * 1024
    },
    fileFilter: (req, file, callback) => {
      if (!Object.prototype.hasOwnProperty.call(avatarExtensions, file.mimetype)) {
        return callback(null, false);
      }
      return callback(null, true);
    }
  });
}
const avatarUpload = createImageUpload(avatarsDirectory);
const postImageUpload = createImageUpload(postsDirectory);
const projectCoverUpload = createImageUpload(projectsDirectory);
const cvUpload = multer({
  storage: multer.diskStorage({
    destination: cvsDirectory,
    filename: (req, file, callback) => {
      callback(null, `${Date.now()}-${crypto.randomBytes(16).toString("hex")}.pdf`);
    }
  }),
  limits: {
    fileSize: 5 * 1024 * 1024
  },
  fileFilter: (req, file, callback) => {
    if (file.mimetype !== "application/pdf") {
      return callback(null, false);
    }
    return callback(null, true);
  }
});

function getPagination(query) {
  const pageValue = query.page === undefined ? "1" : query.page;
  const limitValue = query.limit === undefined ? "20" : query.limit;
  if (
    typeof pageValue !== "string" ||
    !/^\d+$/.test(pageValue) ||
    typeof limitValue !== "string" ||
    !/^\d+$/.test(limitValue)
  ) {
    return null;
  }

  const page = Number(pageValue);
  const requestedLimit = Number(limitValue);
  const limit = Math.min(requestedLimit, 50);
  const skip = (page - 1) * limit;
  if (
    !Number.isSafeInteger(page) ||
    page < 1 ||
    !Number.isSafeInteger(requestedLimit) ||
    requestedLimit < 1 ||
    !Number.isSafeInteger(skip) ||
    !Number.isSafeInteger(skip + limit)
  ) {
    return null;
  }

  return { limit, skip };
}

app.use(compression());
app.use(cors());
app.use(express.json());
app.use("/uploads", express.static(path.join(__dirname, "uploads")));

function getPublicUser(user) {
  const publicUser = user.toObject();
  delete publicUser.password;
  return publicUser;
}

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function getSettings(user) {
  return {
    theme: user.theme,
    colorBlindMode: user.colorBlindMode,
    fontSize: user.fontSize,
    highContrast: user.highContrast,
    isPrivateAccount: user.isPrivateAccount,
    notificationPreferences: user.notificationPreferences
  };
}

function isProjectMember(project, userId) {
  return project.owner.equals(userId) ||
    project.collaborators.some((collaboratorId) => collaboratorId.equals(userId));
}

async function createNotification(notification) {
  if (notification.recipient.toString() === notification.sender.toString()) {
    return;
  }

  const preferenceKey = notificationPreferenceByType[notification.type];
  const recipient = await User.findById(notification.recipient)
    .select("notificationPreferences");
  if (
    recipient &&
    recipient.notificationPreferences &&
    recipient.notificationPreferences[preferenceKey] === false
  ) {
    return;
  }

  await Notification.create(notification);
}

app.post("/api/auth/register", async (req, res, next) => {
  try {
    const {
      fullName,
      username,
      email,
      password,
      role,
      skills,
      colorBlindMode
    } = req.body || {};

    if (
      typeof fullName !== "string" ||
      typeof username !== "string" ||
      typeof email !== "string" ||
      typeof password !== "string" ||
      password.length < 6
    ) {
      return res.status(400).json({
        message: "Gerekli kullanıcı bilgilerini ve en az 6 karakterli bir şifre girin."
      });
    }

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({
        message: "JWT_SECRET ortam değişkeni tanımlanmamış."
      });
    }

    const normalizedEmail = email.trim().toLowerCase();
    const normalizedUsername = username.trim().toLowerCase();
    const existingUser = await User.findOne({
      $or: [{ email: normalizedEmail }, { username: normalizedUsername }]
    });

    if (existingUser) {
      return res.status(400).json({
        message: "Bu e-posta adresi veya kullanıcı adı zaten kayıtlı."
      });
    }

    const user = new User({
      fullName,
      username,
      email,
      password: await bcrypt.hash(password, 10),
      role,
      skills,
      colorBlindMode
    });
    const token = jwt.sign({ userId: user._id }, process.env.JWT_SECRET, {
      expiresIn: "7d"
    });

    await user.save();

    return res.status(201).json({
      user: getPublicUser(user),
      token
    });
  } catch (error) {
    if (error.code === 11000 || error.name === "ValidationError") {
      return res.status(400).json({
        message: error.code === 11000
          ? "Bu e-posta adresi veya kullanıcı adı zaten kayıtlı."
          : error.message
      });
    }

    return next(error);
  }
});

app.post("/api/auth/login", async (req, res, next) => {
  try {
    const { email, password } = req.body || {};

    if (typeof email !== "string" || typeof password !== "string") {
      return res.status(400).json({
        message: "E-posta ve şifre gereklidir."
      });
    }

    const user = await User.findOne({ email: email.trim().toLowerCase() });
    if (!user || !(await bcrypt.compare(password, user.password))) {
      return res.status(400).json({
        message: "E-posta veya şifre hatalı."
      });
    }

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({
        message: "JWT_SECRET ortam değişkeni tanımlanmamış."
      });
    }

    const token = jwt.sign({ userId: user._id }, process.env.JWT_SECRET, {
      expiresIn: "7d"
    });

    return res.status(200).json({
      user: getPublicUser(user),
      token
    });
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/auth/accessibility/:id", async (req, res, next) => {
  try {
    const { id } = req.params;
    const { colorBlindMode } = req.body || {};

    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kullanıcı ID formatı."
      });
    }

    if (typeof colorBlindMode !== "string") {
      return res.status(400).json({
        message: "Geçerli bir colorBlindMode değeri gereklidir."
      });
    }

    const user = await User.findByIdAndUpdate(
      id,
      { colorBlindMode },
      { new: true, runValidators: true }
    ).select("-password");

    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json({ user });
  } catch (error) {
    if (error.name === "ValidationError") {
      return res.status(400).json({ message: error.message });
    }

    return next(error);
  }
});

app.get("/api/settings", auth, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId).select(
      "theme colorBlindMode fontSize highContrast isPrivateAccount notificationPreferences"
    );
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json(getSettings(user));
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/settings/appearance", auth, async (req, res, next) => {
  try {
    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    const updates = {};
    const allowedValues = {
      theme: ["light", "dark", "system"],
      colorBlindMode: ["none", "protanopia", "deuteranopia", "tritanopia"],
      fontSize: ["normal", "large", "xlarge"]
    };

    for (const field of Object.keys(allowedValues)) {
      if (Object.prototype.hasOwnProperty.call(body, field)) {
        if (
          typeof body[field] !== "string" ||
          !allowedValues[field].includes(body[field])
        ) {
          return res.status(400).json({
            message: `Geçersiz ${field} ayarı.`
          });
        }
        updates[field] = body[field];
      }
    }

    if (Object.prototype.hasOwnProperty.call(body, "highContrast")) {
      if (typeof body.highContrast !== "boolean") {
        return res.status(400).json({
          message: "highContrast değeri boolean olmalıdır."
        });
      }
      updates.highContrast = body.highContrast;
    }

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({
        message: "Güncellenecek görünüm ayarı sağlanmalıdır."
      });
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true }
    ).select(
      "theme colorBlindMode fontSize highContrast isPrivateAccount notificationPreferences"
    );
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json(getSettings(user));
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.patch("/api/settings/preferences", auth, async (req, res, next) => {
  try {
    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    const updates = {};

    if (Object.prototype.hasOwnProperty.call(body, "isPrivateAccount")) {
      if (typeof body.isPrivateAccount !== "boolean") {
        return res.status(400).json({
          message: "isPrivateAccount değeri boolean olmalıdır."
        });
      }
      updates.isPrivateAccount = body.isPrivateAccount;
    }

    if (Object.prototype.hasOwnProperty.call(body, "notificationPreferences")) {
      const preferences = body.notificationPreferences;
      const preferenceKeys = ["likes", "comments", "follows", "labInvites"];
      if (
        !preferences ||
        typeof preferences !== "object" ||
        Array.isArray(preferences)
      ) {
        return res.status(400).json({
          message: "notificationPreferences bir nesne olmalıdır."
        });
      }

      const unknownKeys = Object.keys(preferences).filter(
        (key) => !preferenceKeys.includes(key)
      );
      if (unknownKeys.length > 0) {
        return res.status(400).json({
          message: "Bilinmeyen bildirim tercihi gönderildi."
        });
      }

      for (const key of preferenceKeys) {
        if (Object.prototype.hasOwnProperty.call(preferences, key)) {
          if (typeof preferences[key] !== "boolean") {
            return res.status(400).json({
              message: `notificationPreferences.${key} değeri boolean olmalıdır.`
            });
          }
          updates[`notificationPreferences.${key}`] = preferences[key];
        }
      }
    }

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({
        message: "Güncellenecek gizlilik veya bildirim tercihi sağlanmalıdır."
      });
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true }
    ).select(
      "theme colorBlindMode fontSize highContrast isPrivateAccount notificationPreferences"
    );
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json(getSettings(user));
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.put("/api/settings/password", auth, async (req, res, next) => {
  try {
    const { currentPassword, newPassword } = req.body || {};
    if (
      typeof currentPassword !== "string" ||
      typeof newPassword !== "string" ||
      newPassword.length < 6
    ) {
      return res.status(400).json({
        message: "Mevcut şifre ve en az 6 karakterli yeni şifre gereklidir."
      });
    }

    const user = await User.findById(req.userId);
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }
    if (!(await bcrypt.compare(currentPassword, user.password))) {
      return res.status(400).json({
        message: "Mevcut şifre hatalı."
      });
    }

    user.password = await bcrypt.hash(newPassword, 10);
    await user.save();
    return res.status(200).json({
      message: "Şifre başarıyla güncellendi."
    });
  } catch (error) {
    if (error.name === "ValidationError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.delete("/api/settings/account", auth, async (req, res, next) => {
  try {
    const { password } = req.body || {};
    if (typeof password !== "string") {
      return res.status(400).json({
        message: "Hesabı silmek için şifre onayı gereklidir."
      });
    }

    const user = await User.findById(req.userId);
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }
    if (!(await bcrypt.compare(password, user.password))) {
      return res.status(400).json({
        message: "Şifre hatalı."
      });
    }

    await user.deleteOne();
    return res.status(200).json({
      message: "Hesabınız kalıcı olarak silindi."
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users", async (req, res, next) => {
  try {
    const { skill, search } = req.query;
    const filter = {};

    if (skill !== undefined) {
      if (typeof skill !== "string" || !skill.trim()) {
        return res.status(400).json({
          message: "skill parametresi boş olmayan bir beceri adı olmalıdır."
        });
      }
      filter.skills = skill.trim();
    }

    if (search !== undefined) {
      if (typeof search !== "string" || !search.trim()) {
        return res.status(400).json({
          message: "search parametresi boş olmayan bir arama metni olmalıdır."
        });
      }
      const searchPattern = new RegExp(escapeRegex(search.trim()), "i");
      filter.$or = [
        { fullName: searchPattern },
        { username: searchPattern }
      ];
    }

    const users = await User.find(filter).select("-password -cvUrl -phone").lean();
    return res.status(200).json(users);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/users/:id", async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kullanıcı ID formatı."
      });
    }

    const user = await User.findById(id)
      .select("-password -cvUrl -phone")
      .populate("followers", "fullName username role avatarUrl")
      .populate("following", "fullName username role avatarUrl");

    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json(user);
  } catch (error) {
    return next(error);
  }
});

app.put("/api/users/profile", auth, async (req, res, next) => {
  try {
    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    const allowedFields = [
      "fullName",
      "bio",
      "skills",
      "githubUrl",
      "linkedinUrl",
      "phone",
      "portfolioUrl",
      "role",
      "colorBlindMode"
    ];
    const updates = {};

    allowedFields.forEach((field) => {
      if (Object.prototype.hasOwnProperty.call(body, field)) {
        updates[field] = body[field];
      }
    });

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({
        message: "Güncellenecek profil alanı sağlanmalıdır."
      });
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true, runValidators: true }
    ).select("-password");

    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json(user);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/users/avatar", auth, avatarUpload.single("avatar"), async (req, res, next) => {
  try {
    if (!req.file) {
      return res.status(400).json({
        message: "JPEG, PNG veya WebP formatında bir avatar dosyası gereklidir."
      });
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { avatarUrl: `/uploads/avatars/${req.file.filename}` },
      { new: true, runValidators: true }
    ).select("-password");

    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json({ user });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/users/cv", auth, cvUpload.single("cv"), async (req, res, next) => {
  try {
    if (!req.file) {
      return res.status(400).json({
        message: "En fazla 5 MB boyutunda bir PDF özgeçmiş dosyası gereklidir."
      });
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { cvUrl: `/uploads/cvs/${req.file.filename}` },
      { new: true, runValidators: true }
    ).select("-password");

    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    return res.status(200).json({ user });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/users/:id/follow", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kullanıcı ID formatı."
      });
    }
    if (new mongoose.Types.ObjectId(id).equals(req.userId)) {
      return res.status(400).json({
        message: "Kendinizi takip edemezsiniz."
      });
    }

    const [currentUser, targetUser] = await Promise.all([
      User.findById(req.userId),
      User.findById(id)
    ]);
    if (!currentUser || !targetUser) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    const alreadyFollowing = currentUser.following.some(
      (followingId) => followingId.equals(targetUser._id)
    );
    const currentUserUpdate = alreadyFollowing
      ? { $pull: { following: targetUser._id } }
      : { $addToSet: { following: targetUser._id } };
    const targetUserUpdate = alreadyFollowing
      ? { $pull: { followers: currentUser._id } }
      : { $addToSet: { followers: currentUser._id } };

    await Promise.all([
      User.updateOne({ _id: currentUser._id }, currentUserUpdate),
      User.updateOne({ _id: targetUser._id }, targetUserUpdate)
    ]);

    if (!alreadyFollowing) {
      await createNotification({
        recipient: targetUser._id,
        sender: currentUser._id,
        type: "follow",
        message: "Yeni bir kullanıcı sizi takip etmeye başladı."
      });
    }

    return res.status(200).json({ following: !alreadyFollowing });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/notifications", auth, async (req, res, next) => {
  try {
    const notifications = await Notification.find({ recipient: req.userId })
      .sort({ createdAt: -1 })
      .populate("sender", "fullName username");

    return res.status(200).json(notifications);
  } catch (error) {
    return next(error);
  }
});

app.patch("/api/notifications/read", auth, async (req, res, next) => {
  try {
    const result = await Notification.updateMany(
      { recipient: req.userId, isRead: false },
      { $set: { isRead: true } }
    );

    return res.status(200).json({
      message: "Bildirimler okundu olarak işaretlendi.",
      modifiedCount: result.modifiedCount
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/health", (req, res) => {
  const databaseConnected = mongoose.connection.readyState === 1;

  res.status(databaseConnected ? 200 : 503).json({
    status: databaseConnected ? "healthy" : "degraded",
    database: databaseConnected ? "connected" : "disconnected",
    uptime: process.uptime(),
    memoryUsage: process.memoryUsage(),
    timestamp: new Date().toISOString()
  });
});

app.get("/api/careers", async (req, res, next) => {
  try {
    const careers = await Career.find()
      .select("-applicants")
      .sort({ title: 1 });
    res.status(200).json(careers);
  } catch (error) {
    next(error);
  }
});

app.post("/api/careers", auth, async (req, res, next) => {
  try {
    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    const titleSlug = typeof body.title === "string"
      ? body.title
        .trim()
        .toLowerCase()
        .replace(/ı/g, "i")
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .replace(/[^a-z0-9]+/g, "-")
        .replace(/^-|-$/g, "")
      : "";
    const slug = typeof body.slug === "string" && body.slug.trim()
      ? body.slug.trim().toLowerCase()
      : `${titleSlug || "ilan"}-${crypto.randomBytes(4).toString("hex")}`;
    const career = new Career({
      title: body.title,
      slug,
      description: body.description,
      postedBy: req.userId,
      company: body.company,
      location: body.location,
      employmentType: body.employmentType,
      requiredSkills: body.requiredSkills,
      isEasyApply: body.isEasyApply,
      skills: body.skills,
      roadmap: body.roadmap,
      icon: body.icon
    });

    await career.save();
    return res.status(201).json(career);
  } catch (error) {
    if (error.code === 11000 || error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({
        message: error.code === 11000 ? "Bu ilan slug değeri zaten kullanılıyor." : error.message
      });
    }
    return next(error);
  }
});

app.get("/api/careers/:id/events", async (req, res, next) => {
  try {
    const { id } = req.params;

    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kariyer ID formatı."
      });
    }

    const career = await Career.findById(id).select("-applicants");
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }

    const events = await Event.find({ careerId: career._id })
      .sort({ startDate: 1 })
      .populate("careerId", "-applicants");

    res.status(200).json(events);
  } catch (error) {
    next(error);
  }
});

app.get("/api/careers/:idOrSlug", async (req, res, next) => {
  try {
    const { idOrSlug } = req.params;
    const query = mongoose.isValidObjectId(idOrSlug)
      ? { $or: [{ _id: idOrSlug }, { slug: idOrSlug }] }
      : { slug: idOrSlug };

    const career = await Career.findOne(query).select("-applicants");
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }

    const events = await Event.find({ careerId: career._id })
      .sort({ startDate: 1 })
      .populate("careerId", "-applicants");

    res.status(200).json({
      career,
      events
    });
  } catch (error) {
    next(error);
  }
});

app.post("/api/careers/:id/apply", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    const { note } = req.body || {};
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kariyer ID formatı."
      });
    }
    if (note !== undefined && typeof note !== "string") {
      return res.status(400).json({
        message: "Başvuru notu metin olmalıdır."
      });
    }

    const career = await Career.findById(id);
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }
    if (career.applicants.some((application) => application.user.equals(req.userId))) {
      return res.status(400).json({
        message: "Bu kariyere daha önce başvurdunuz."
      });
    }

    const updatedCareer = await Career.findOneAndUpdate(
      { _id: id, "applicants.user": { $ne: req.userId } },
      {
        $push: {
          applicants: {
            user: req.userId,
            note: note === undefined ? "" : note.trim()
          }
        }
      },
      { new: true, runValidators: true }
    );
    if (!updatedCareer) {
      return res.status(400).json({
        message: "Bu kariyere daha önce başvurdunuz."
      });
    }

    const application = updatedCareer.applicants[updatedCareer.applicants.length - 1];
    return res.status(201).json({
      message: "Kariyer başvurusu oluşturuldu.",
      application
    });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/careers/:id/easy-apply", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kariyer ID formatı."
      });
    }

    const career = await Career.findById(id);
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }
    if (!career.isEasyApply) {
      return res.status(400).json({
        message: "Bu ilan kolay başvuruyu desteklemiyor."
      });
    }
    if (career.applicants.some(
      (application) => application.user && application.user.equals(req.userId)
    )) {
      return res.status(400).json({
        message: "Bu kariyere daha önce başvurdunuz."
      });
    }

    const user = await User.findById(req.userId).select("cvUrl phone skills");
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }
    if (!user.cvUrl) {
      return res.status(400).json({
        message: "Kolay başvuru için önce profilinize CV yüklemelisiniz"
      });
    }

    const updatedCareer = await Career.findOneAndUpdate(
      {
        _id: id,
        isEasyApply: { $ne: false },
        "applicants.user": { $ne: user._id }
      },
      {
        $push: {
          applicants: {
            user: user._id,
            cvSnapshotUrl: user.cvUrl,
            phoneSnapshot: user.phone
          }
        }
      },
      { new: true, runValidators: true }
    );
    if (!updatedCareer) {
      const currentCareer = await Career.findById(id).select("isEasyApply");
      if (!currentCareer) {
        return res.status(404).json({
          message: "Kariyer bulunamadı."
        });
      }
      if (!currentCareer.isEasyApply) {
        return res.status(400).json({
          message: "Bu ilan kolay başvuruyu desteklemiyor."
        });
      }
      return res.status(400).json({
        message: "Bu kariyere daha önce başvurdunuz."
      });
    }

    await updatedCareer.populate("applicants.user", "fullName username email skills");
    const application = updatedCareer.applicants[updatedCareer.applicants.length - 1];
    return res.status(201).json({
      message: "Başvurunuz başarıyla gönderildi.",
      application
    });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.get("/api/careers/:id/applicants", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz kariyer ID formatı."
      });
    }

    const career = await Career.findById(id);
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }
    if (!career.postedBy || !career.postedBy.equals(req.userId)) {
      return res.status(403).json({
        message: "Bu ilanın başvuranlarını görme yetkiniz yok."
      });
    }

    await career.populate("applicants.user", "fullName username email skills");
    return res.status(200).json(career.applicants.map((application) => ({
      fullName: application.user ? application.user.fullName : null,
      username: application.user ? application.user.username : null,
      email: application.user ? application.user.email : null,
      skills: application.user ? application.user.skills : [],
      cvSnapshotUrl: application.cvSnapshotUrl,
      phoneSnapshot: application.phoneSnapshot
    })));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/events", async (req, res, next) => {
  try {
    const { careerId } = req.query;
    const filter = {};

    if (careerId) {
      if (!mongoose.isValidObjectId(careerId)) {
        return res.status(400).json({
          message: "Geçersiz careerId parametresi."
        });
      }

      const careerExists = await Career.exists({ _id: careerId });
      if (!careerExists) {
        return res.status(404).json({
          message: "Filtrelenen kariyer bulunamadı."
        });
      }

      filter.careerId = careerId;
    }

    const events = await Event.find(filter)
      .sort({ startDate: 1 })
      .populate("careerId", "-applicants");

    res.status(200).json(events);
  } catch (error) {
    next(error);
  }
});

app.post("/api/events/:id/register", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz etkinlik ID formatı."
      });
    }

    const event = await Event.findById(id);
    if (!event) {
      return res.status(404).json({
        message: "Etkinlik bulunamadı."
      });
    }

    const participantIndex = event.participants.findIndex(
      (participantId) => participantId.equals(req.userId)
    );
    if (participantIndex === -1) {
      event.participants.push(req.userId);
    } else {
      event.participants.splice(participantIndex, 1);
    }

    await event.save();
    await event.populate("participants", "fullName username");
    return res.status(200).json(event);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.get("/api/posts", async (req, res, next) => {
  try {
    const { tag } = req.query;
    const pagination = getPagination(req.query);
    const filter = {};

    if (!pagination) {
      return res.status(400).json({
        message: "page pozitif bir tam sayı, limit ise 1 veya daha büyük bir tam sayı olmalıdır."
      });
    }

    if (tag !== undefined) {
      if (typeof tag !== "string" || !tag.trim()) {
        return res.status(400).json({
          message: "tag parametresi boş olmayan bir etiket olmalıdır."
        });
      }
      filter.tags = tag.trim();
    }

    const posts = await Post.find(filter)
      .sort({ createdAt: -1 })
      .skip(pagination.skip)
      .limit(pagination.limit)
      .populate("author", "fullName username role avatarUrl")
      .populate("comments.user", "fullName username avatarUrl")
      .lean();

    return res.status(200).json(posts);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/posts", auth, async (req, res, next) => {
  try {
    const body = req.body || {};
    const post = new Post({
      author: req.userId,
      content: body.content,
      codeSnippet: body.codeSnippet,
      codeLanguage: body.codeLanguage,
      tags: body.tags
    });

    await post.save();
    return res.status(201).json(post);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post(
  "/api/posts/:id/image",
  auth,
  async (req, res, next) => {
    try {
      const { id } = req.params;
      if (!mongoose.isValidObjectId(id)) {
        return res.status(400).json({
          message: "Geçersiz gönderi ID formatı."
        });
      }

      const post = await Post.findById(id);
      if (!post) {
        return res.status(404).json({
          message: "Gönderi bulunamadı."
        });
      }
      if (!post.author.equals(req.userId)) {
        return res.status(403).json({
          message: "Yalnızca gönderi sahibi görsel ekleyebilir."
        });
      }

      req.post = post;
      return next();
    } catch (error) {
      return next(error);
    }
  },
  postImageUpload.single("image"),
  async (req, res, next) => {
    try {
      if (!req.file) {
        return res.status(400).json({
          message: "JPEG, PNG veya WebP formatında bir görsel gereklidir."
        });
      }

      req.post.imageUrl = `/uploads/posts/${req.file.filename}`;
      await req.post.save();
      return res.status(200).json({ post: req.post });
    } catch (error) {
      if (error.name === "ValidationError" || error.name === "CastError") {
        return res.status(400).json({ message: error.message });
      }
      return next(error);
    }
  }
);

app.post("/api/posts/:id/like", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz gönderi ID formatı."
      });
    }

    const post = await Post.findById(id);
    if (!post) {
      return res.status(404).json({
        message: "Gönderi bulunamadı."
      });
    }

    const likeIndex = post.likes.findIndex(
      (userId) => userId.equals(req.userId)
    );
    const liked = likeIndex === -1;
    if (liked) {
      post.likes.push(req.userId);
    } else {
      post.likes.splice(likeIndex, 1);
    }

    await post.save();
    if (liked) {
      await createNotification({
        recipient: post.author,
        sender: req.userId,
        type: "post_like",
        message: "Yeni bir kullanıcı gönderinizi beğendi.",
        relatedId: post._id
      });
    }
    return res.status(200).json(post);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/posts/:id/comments", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    const { text } = req.body || {};
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz gönderi ID formatı."
      });
    }
    if (typeof text !== "string" || !text.trim()) {
      return res.status(400).json({
        message: "Yorum metni boş olmayan bir metin olmalıdır."
      });
    }

    const post = await Post.findById(id);
    if (!post) {
      return res.status(404).json({
        message: "Gönderi bulunamadı."
      });
    }

    post.comments.push({ user: req.userId, text: text.trim() });
    await post.save();
    await createNotification({
      recipient: post.author,
      sender: req.userId,
      type: "post_comment",
      message: "Gönderinize yeni bir yorum yapıldı.",
      relatedId: post._id
    });
    await post.populate("comments.user", "fullName username");
    return res.status(201).json({ comments: post.comments });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.get("/api/projects", async (req, res, next) => {
  try {
    const { type, tech } = req.query;
    const pagination = getPagination(req.query);
    const filter = {};

    if (!pagination) {
      return res.status(400).json({
        message: "page pozitif bir tam sayı, limit ise 1 veya daha büyük bir tam sayı olmalıdır."
      });
    }

    if (type !== undefined) {
      if (typeof type !== "string" || !["project", "lab"].includes(type)) {
        return res.status(400).json({
          message: "type parametresi 'project' veya 'lab' olmalıdır."
        });
      }
      filter.type = type;
    }

    if (tech !== undefined) {
      if (typeof tech !== "string" || !tech.trim()) {
        return res.status(400).json({
          message: "tech parametresi boş olmayan bir teknoloji adı olmalıdır."
        });
      }
      filter.techStack = tech.trim();
    }

    const projects = await Project.find(filter)
      .sort({ createdAt: -1 })
      .skip(pagination.skip)
      .limit(pagination.limit)
      .populate("owner", "fullName username role avatarUrl")
      .populate("collaborators", "fullName username role avatarUrl")
      .lean();

    return res.status(200).json(projects);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/projects", auth, async (req, res, next) => {
  try {
    const body = req.body || {};
    const project = new Project({
      title: body.title,
      description: body.description,
      type: body.type,
      techStack: body.techStack,
      repoUrl: body.repoUrl,
      liveUrl: body.liveUrl,
      lookingForTeam: body.lookingForTeam,
      topic: body.topic,
      difficulty: body.difficulty,
      introContent: body.introContent,
      challenges: body.challenges,
      owner: req.userId
    });

    await project.save();
    return res.status(201).json(project);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post(
  "/api/projects/:id/cover",
  auth,
  async (req, res, next) => {
    try {
      const { id } = req.params;
      if (!mongoose.isValidObjectId(id)) {
        return res.status(400).json({
          message: "Geçersiz proje ID formatı."
        });
      }

      const project = await Project.findById(id);
      if (!project) {
        return res.status(404).json({
          message: "Proje veya Lab bulunamadı."
        });
      }
      if (!project.owner.equals(req.userId)) {
        return res.status(403).json({
          message: "Yalnızca proje sahibi kapak görseli yükleyebilir."
        });
      }

      req.project = project;
      return next();
    } catch (error) {
      return next(error);
    }
  },
  projectCoverUpload.single("cover"),
  async (req, res, next) => {
    try {
      if (!req.file) {
        return res.status(400).json({
          message: "JPEG, PNG veya WebP formatında bir kapak görseli gereklidir."
        });
      }

      req.project.coverImageUrl = `/uploads/projects/${req.file.filename}`;
      await req.project.save();
      return res.status(200).json({ project: req.project });
    } catch (error) {
      if (error.name === "ValidationError" || error.name === "CastError") {
        return res.status(400).json({ message: error.message });
      }
      return next(error);
    }
  }
);

app.post("/api/projects/:id/join", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }

    const collaboratorIndex = project.collaborators.findIndex(
      (collaboratorId) => collaboratorId.equals(req.userId)
    );
    let joined = false;

    if (collaboratorIndex !== -1) {
      project.collaborators.splice(collaboratorIndex, 1);
    } else {
      if (project.owner.equals(req.userId)) {
        return res.status(400).json({
          message: "Proje sahibi kendi projesine ekip üyesi olarak katılamaz."
        });
      }
      if (!project.lookingForTeam) {
        return res.status(400).json({
          message: "Bu proje şu anda ekip arkadaşı aramıyor."
        });
      }
      project.collaborators.push(req.userId);
      joined = true;
    }

    await project.save();
    if (joined) {
      await createNotification({
        recipient: project.owner,
        sender: req.userId,
        type: "project_join",
        message: "Yeni bir kullanıcı projenize veya Lab'ınıza katıldı.",
        relatedId: project._id
      });
    }
    await project.populate([
      { path: "owner", select: "fullName username role" },
      { path: "collaborators", select: "fullName username role" }
    ]);
    return res.status(200).json(project);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/projects/:id/like", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }

    const likeIndex = project.likes.findIndex(
      (userId) => userId.equals(req.userId)
    );
    const liked = likeIndex === -1;
    if (liked) {
      project.likes.push(req.userId);
    } else {
      project.likes.splice(likeIndex, 1);
    }

    await project.save();
    if (liked) {
      await createNotification({
        recipient: project.owner,
        sender: req.userId,
        type: "project_like",
        message: "Yeni bir kullanıcı projenizi veya Lab'ınızı beğendi.",
        relatedId: project._id
      });
    }
    return res.status(200).json(project);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.post("/api/projects/:id/comments", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    const { text } = req.body || {};
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }
    if (typeof text !== "string" || !text.trim()) {
      return res.status(400).json({
        message: "Yorum metni boş olmayan bir metin olmalıdır."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }

    project.comments.push({ user: req.userId, text: text.trim() });
    await project.save();
    await createNotification({
      recipient: project.owner,
      sender: req.userId,
      type: "project_comment",
      message: "Projenize veya Lab'ınıza yeni bir yorum yapıldı.",
      relatedId: project._id
    });
    await project.populate("comments.user", "fullName username role");
    return res.status(201).json({ comments: project.comments });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.get("/api/projects/:id/tasks", async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }

    await project.populate([
      { path: "tasks.assignedTo", select: "fullName username" },
      { path: "tasks.createdBy", select: "fullName username" }
    ]);
    return res.status(200).json(project.tasks);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/projects/:id/tasks", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }
    if (!isProjectMember(project, req.userId)) {
      return res.status(403).json({
        message: "Yalnızca proje sahibi veya katılımcıları görev ekleyebilir."
      });
    }

    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    if (
      body.status !== undefined &&
      (typeof body.status !== "string" || !TASK_STATUSES.includes(body.status))
    ) {
      return res.status(400).json({
        message: "status todo, in_progress veya done olmalıdır."
      });
    }
    if (
      body.assignedTo !== undefined &&
      body.assignedTo !== null &&
      (
        typeof body.assignedTo !== "string" ||
        !mongoose.isValidObjectId(body.assignedTo) ||
        !isProjectMember(project, body.assignedTo)
      )
    ) {
      return res.status(400).json({
        message: "Görev yalnızca proje sahibi veya bir katılımcıya atanabilir."
      });
    }

    project.tasks.push({
      title: body.title,
      description: body.description,
      status: body.status,
      assignedTo: body.assignedTo || undefined,
      createdBy: req.userId
    });

    await project.save();
    const taskId = project.tasks[project.tasks.length - 1]._id;
    await project.populate([
      { path: "tasks.assignedTo", select: "fullName username" },
      { path: "tasks.createdBy", select: "fullName username" }
    ]);
    return res.status(201).json({
      task: project.tasks.id(taskId)
    });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.patch("/api/projects/:id/tasks/:taskId", auth, async (req, res, next) => {
  try {
    const { id, taskId } = req.params;
    if (!mongoose.isValidObjectId(id) || !mongoose.isValidObjectId(taskId)) {
      return res.status(400).json({
        message: "Geçersiz proje veya görev ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }
    if (!isProjectMember(project, req.userId)) {
      return res.status(403).json({
        message: "Yalnızca proje sahibi veya katılımcıları görev güncelleyebilir."
      });
    }

    const task = project.tasks.id(taskId);
    if (!task) {
      return res.status(404).json({
        message: "Görev bulunamadı."
      });
    }

    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    if (
      Object.prototype.hasOwnProperty.call(body, "status") &&
      (typeof body.status !== "string" || !TASK_STATUSES.includes(body.status))
    ) {
      return res.status(400).json({
        message: "status todo, in_progress veya done olmalıdır."
      });
    }
    const allowedFields = ["status", "title", "description"];
    let hasUpdates = false;
    allowedFields.forEach((field) => {
      if (Object.prototype.hasOwnProperty.call(body, field)) {
        task.set(field, body[field]);
        hasUpdates = true;
      }
    });

    if (Object.prototype.hasOwnProperty.call(body, "assignedTo")) {
      if (body.assignedTo === null) {
        task.assignedTo = undefined;
      } else if (
        typeof body.assignedTo !== "string" ||
        !mongoose.isValidObjectId(body.assignedTo) ||
        !isProjectMember(project, body.assignedTo)
      ) {
        return res.status(400).json({
          message: "Görev yalnızca proje sahibi veya bir katılımcıya atanabilir."
        });
      } else {
        task.assignedTo = body.assignedTo;
      }
      hasUpdates = true;
    }

    if (!hasUpdates) {
      return res.status(400).json({
        message: "Güncellenecek görev alanı sağlanmalıdır."
      });
    }

    await project.save();
    await project.populate([
      { path: "tasks.assignedTo", select: "fullName username" },
      { path: "tasks.createdBy", select: "fullName username" }
    ]);
    return res.status(200).json({
      task: project.tasks.id(taskId)
    });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.delete("/api/projects/:id/tasks/:taskId", auth, async (req, res, next) => {
  try {
    const { id, taskId } = req.params;
    if (!mongoose.isValidObjectId(id) || !mongoose.isValidObjectId(taskId)) {
      return res.status(400).json({
        message: "Geçersiz proje veya görev ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }

    const task = project.tasks.id(taskId);
    if (!task) {
      return res.status(404).json({
        message: "Görev bulunamadı."
      });
    }
    if (!project.owner.equals(req.userId) && !task.createdBy.equals(req.userId)) {
      return res.status(403).json({
        message: "Yalnızca proje sahibi veya görevi oluşturan kişi silebilir."
      });
    }

    project.tasks.pull(taskId);
    await project.save();
    return res.status(200).json({
      message: "Görev silindi."
    });
  } catch (error) {
    return next(error);
  }
});

app.put("/api/projects/:id", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }
    if (project.owner.toString() !== req.userId) {
      return res.status(403).json({
        message: "Bu projeyi güncelleme yetkiniz yok."
      });
    }

    const body = req.body && typeof req.body === "object" && !Array.isArray(req.body)
      ? req.body
      : {};
    const allowedFields = [
      "title",
      "description",
      "type",
      "techStack",
      "repoUrl",
      "liveUrl",
      "lookingForTeam",
      "topic",
      "difficulty",
      "introContent",
      "challenges"
    ];
    let hasUpdates = false;
    allowedFields.forEach((field) => {
      if (Object.prototype.hasOwnProperty.call(body, field)) {
        project.set(field, body[field]);
        hasUpdates = true;
      }
    });

    if (!hasUpdates) {
      return res.status(400).json({
        message: "Güncellenecek proje alanı sağlanmalıdır."
      });
    }

    await project.save();
    return res.status(200).json(project);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.delete("/api/projects/:id", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz proje ID formatı."
      });
    }

    const project = await Project.findById(id);
    if (!project) {
      return res.status(404).json({
        message: "Proje veya Lab bulunamadı."
      });
    }
    if (project.owner.toString() !== req.userId) {
      return res.status(403).json({
        message: "Bu projeyi silme yetkiniz yok."
      });
    }

    await project.deleteOne();
    return res.status(200).json({
      message: "Proje veya Lab silindi."
    });
  } catch (error) {
    return next(error);
  }
});

app.delete("/api/posts/:id", auth, async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz gönderi ID formatı."
      });
    }

    const post = await Post.findById(id);
    if (!post) {
      return res.status(404).json({
        message: "Gönderi bulunamadı."
      });
    }
    if (post.author.toString() !== req.userId) {
      return res.status(403).json({
        message: "Bu gönderiyi silme yetkiniz yok."
      });
    }

    await post.deleteOne();
    return res.status(200).json({
      message: "Gönderi silindi."
    });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/messages/conversations", auth, async (req, res, next) => {
  try {
    const messages = await Message.find({
      $or: [{ sender: req.userId }, { receiver: req.userId }]
    })
      .sort({ createdAt: -1, _id: -1 })
      .populate("sender", "fullName username avatarUrl")
      .populate("receiver", "fullName username avatarUrl");

    const conversations = new Map();
    messages.forEach((message) => {
      if (!message.sender || !message.receiver) {
        return;
      }

      const otherUser = message.sender._id.toString() === req.userId
        ? message.receiver
        : message.sender;
      const otherUserId = otherUser._id.toString();
      if (!conversations.has(otherUserId)) {
        conversations.set(otherUserId, {
          user: otherUser,
          lastMessage: message
        });
      }
    });

    return res.status(200).json(Array.from(conversations.values()));
  } catch (error) {
    return next(error);
  }
});

app.get("/api/messages/:userId", auth, async (req, res, next) => {
  try {
    const { userId } = req.params;
    if (!mongoose.isValidObjectId(userId)) {
      return res.status(400).json({
        message: "Geçersiz kullanıcı ID formatı."
      });
    }

    const otherUser = await User.findById(userId).select("_id");
    if (!otherUser) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    await Message.updateMany(
      { sender: userId, receiver: req.userId, isRead: false },
      { $set: { isRead: true } }
    );
    const messages = await Message.find({
      $or: [
        { sender: req.userId, receiver: userId },
        { sender: userId, receiver: req.userId }
      ]
    })
      .sort({ createdAt: 1, _id: 1 })
      .populate("sender", "fullName username avatarUrl")
      .populate("receiver", "fullName username avatarUrl");

    return res.status(200).json(messages);
  } catch (error) {
    return next(error);
  }
});

app.post("/api/messages/:userId", auth, async (req, res, next) => {
  try {
    const { userId } = req.params;
    const { content } = req.body || {};
    if (!mongoose.isValidObjectId(userId)) {
      return res.status(400).json({
        message: "Geçersiz kullanıcı ID formatı."
      });
    }
    if (new mongoose.Types.ObjectId(userId).equals(req.userId)) {
      return res.status(400).json({
        message: "Kendinize mesaj gönderemezsiniz."
      });
    }
    if (typeof content !== "string" || !content.trim()) {
      return res.status(400).json({
        message: "Mesaj içeriği boş olmayan bir metin olmalıdır."
      });
    }

    const receiver = await User.findById(userId).select("_id");
    if (!receiver) {
      return res.status(404).json({
        message: "Alıcı kullanıcı bulunamadı."
      });
    }

    const message = new Message({
      sender: req.userId,
      receiver: userId,
      content
    });
    await message.save();
    await message.populate([
      { path: "sender", select: "fullName username avatarUrl" },
      { path: "receiver", select: "fullName username avatarUrl" }
    ]);
    return res.status(201).json(message);
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
    return next(error);
  }
});

app.get("/api/feed/home", auth, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId).select("following skills");
    if (!user) {
      return res.status(404).json({
        message: "Kullanıcı bulunamadı."
      });
    }

    const postCriteria = [];
    if (user.following.length > 0) {
      postCriteria.push({ author: { $in: user.following } });
    }
    if (user.skills.length > 0) {
      postCriteria.push({ tags: { $in: user.skills } });
    }
    const projectCriteria = [];
    if (user.following.length > 0) {
      projectCriteria.push({ owner: { $in: user.following } });
      projectCriteria.push({ collaborators: { $in: user.following } });
    }
    if (user.skills.length > 0) {
      projectCriteria.push({ techStack: { $in: user.skills } });
      projectCriteria.push({ topic: { $in: user.skills } });
    }

    const [posts, projects] = await Promise.all([
      Post.find(postCriteria.length ? { $or: postCriteria } : { _id: { $in: [] } })
        .sort({ createdAt: -1 })
        .populate("author", "fullName username role avatarUrl")
        .populate("comments.user", "fullName username avatarUrl"),
      Project.find(
        projectCriteria.length ? { $or: projectCriteria } : { _id: { $in: [] } }
      )
        .sort({ createdAt: -1 })
        .populate("owner", "fullName username role avatarUrl")
        .populate("collaborators", "fullName username role avatarUrl")
    ]);

    const feed = [
      ...posts.map((post) => ({
        type: "post",
        createdAt: post.createdAt,
        item: post
      })),
      ...projects.map((project) => ({
        type: project.type,
        createdAt: project.createdAt,
        item: project
      }))
    ].sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

    return res.status(200).json(feed);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/feed/explore", async (req, res, next) => {
  try {
    const { topic, search } = req.query;
    const pagination = getPagination(req.query);
    if (!pagination) {
      return res.status(400).json({
        message: "page pozitif bir tam sayı, limit ise 1 veya daha büyük bir tam sayı olmalıdır."
      });
    }

    if (
      topic !== undefined &&
      (typeof topic !== "string" || !topic.trim())
    ) {
      return res.status(400).json({
        message: "topic parametresi boş olmayan bir konu olmalıdır."
      });
    }
    if (
      search !== undefined &&
      (typeof search !== "string" || !search.trim())
    ) {
      return res.status(400).json({
        message: "search parametresi boş olmayan bir arama metni olmalıdır."
      });
    }

    const topicPattern = topic === undefined
      ? null
      : new RegExp(escapeRegex(topic.trim()), "i");
    const searchPattern = search === undefined
      ? null
      : new RegExp(escapeRegex(search.trim()), "i");
    const projectCriteria = [];
    const postCriteria = [];
    if (topicPattern) {
      projectCriteria.push({
        $or: [{ topic: topicPattern }, { techStack: topicPattern }]
      });
      postCriteria.push({ tags: topicPattern });
    }
    if (searchPattern) {
      projectCriteria.push({
        $or: [
          { title: searchPattern },
          { description: searchPattern },
          { topic: searchPattern },
          { techStack: searchPattern }
        ]
      });
      postCriteria.push({
        $or: [
          { content: searchPattern },
          { codeSnippet: searchPattern },
          { codeLanguage: searchPattern },
          { tags: searchPattern }
        ]
      });
    }

    const projectFilter = projectCriteria.length
      ? { $and: projectCriteria }
      : {};
    const postFilter = postCriteria.length
      ? { $and: postCriteria }
      : {};
    const candidateLimit = pagination.skip + pagination.limit;
    const [projects, posts] = await Promise.all([
      Project.aggregate([
        { $match: projectFilter },
        {
          $addFields: {
            engagement: {
              $add: [
                { $size: { $ifNull: ["$likes", []] } },
                { $size: { $ifNull: ["$comments", []] } },
                { $size: { $ifNull: ["$collaborators", []] } }
              ]
            }
          }
        },
        { $sort: { engagement: -1, createdAt: -1, _id: 1 } },
        { $limit: candidateLimit },
        { $project: { engagement: 0 } }
      ]),
      Post.aggregate([
        { $match: postFilter },
        {
          $addFields: {
            engagement: {
              $add: [
                { $size: { $ifNull: ["$likes", []] } },
                { $size: { $ifNull: ["$comments", []] } }
              ]
            }
          }
        },
        { $sort: { engagement: -1, createdAt: -1, _id: 1 } },
        { $limit: candidateLimit },
        { $project: { engagement: 0 } }
      ])
    ]);
    const [populatedProjects, populatedPosts] = await Promise.all([
      Project.populate(projects, [
        { path: "owner", select: "fullName username role avatarUrl" },
        { path: "collaborators", select: "fullName username role avatarUrl" }
      ]),
      Post.populate(posts, [
        { path: "author", select: "fullName username role avatarUrl" },
        { path: "comments.user", select: "fullName username avatarUrl" }
      ])
    ]);

    const popularItems = [
      ...populatedProjects.map((project) => ({
        type: project.type,
        engagement: project.likes.length +
          project.comments.length +
          project.collaborators.length,
        createdAt: project.createdAt,
        item: project
      })),
      ...populatedPosts.map((post) => ({
        type: "post",
        engagement: post.likes.length + post.comments.length,
        createdAt: post.createdAt,
        item: post
      }))
    ].sort((a, b) => (
      b.engagement - a.engagement ||
      new Date(b.createdAt) - new Date(a.createdAt) ||
      String(a.item._id).localeCompare(String(b.item._id))
    )).slice(pagination.skip, candidateLimit);

    return res.status(200).json(popularItems);
  } catch (error) {
    return next(error);
  }
});

app.get("/api/labs/:id/overview", async (req, res, next) => {
  try {
    const { id } = req.params;
    if (!mongoose.isValidObjectId(id)) {
      return res.status(400).json({
        message: "Geçersiz Lab ID formatı."
      });
    }

    const lab = await Project.findOne({ _id: id, type: "lab" }).select(
      "title topic difficulty introContent collaborators challenges"
    );
    if (!lab) {
      return res.status(404).json({
        message: "Lab bulunamadı."
      });
    }

    return res.status(200).json({
      title: lab.title,
      topic: lab.topic,
      difficulty: lab.difficulty,
      introContent: lab.introContent,
      participantCount: lab.collaborators.length,
      challenges: lab.challenges.map((challenge) => ({
        id: challenge._id,
        title: challenge.title
      }))
    });
  } catch (error) {
    return next(error);
  }
});

app.post(
  "/api/labs/:id/challenges/:challengeId/complete",
  auth,
  async (req, res, next) => {
    try {
      const { id, challengeId } = req.params;
      const { submittedCode } = req.body || {};
      if (
        !mongoose.isValidObjectId(id) ||
        !mongoose.isValidObjectId(challengeId)
      ) {
        return res.status(400).json({
          message: "Geçersiz Lab veya uygulama ID formatı."
        });
      }
      if (typeof submittedCode !== "string" || !submittedCode.trim()) {
        return res.status(400).json({
          message: "submittedCode boş olmayan bir metin olmalıdır."
        });
      }

      const lab = await Project.findOne({ _id: id, type: "lab" });
      if (!lab) {
        return res.status(404).json({
          message: "Lab bulunamadı."
        });
      }
      const challenge = lab.challenges.id(challengeId);
      if (!challenge) {
        return res.status(404).json({
          message: "Lab uygulaması bulunamadı."
        });
      }

      const user = await User.findOneAndUpdate(
        {
          _id: req.userId,
          completedChallenges: { $ne: challenge._id }
        },
        {
          $addToSet: { completedChallenges: challenge._id },
          $inc: { points: challenge.rewardPoints }
        },
        { new: true, runValidators: true }
      ).select("points completedChallenges");

      if (user) {
        return res.status(200).json({
          completed: true,
          alreadyCompleted: false,
          awardedPoints: challenge.rewardPoints,
          points: user.points
        });
      }

      const existingUser = await User.findById(req.userId).select(
        "points completedChallenges"
      );
      if (!existingUser) {
        return res.status(404).json({
          message: "Kullanıcı bulunamadı."
        });
      }
      if (existingUser.completedChallenges.some(
        (completedChallengeId) => completedChallengeId.equals(challenge._id)
      )) {
        return res.status(200).json({
          completed: true,
          alreadyCompleted: true,
          awardedPoints: 0,
          points: existingUser.points
        });
      }

      return res.status(409).json({
        message: "Uygulama tamamlanamadı; lütfen tekrar deneyin."
      });
    } catch (error) {
      if (error.name === "ValidationError" || error.name === "CastError") {
        return res.status(400).json({ message: error.message });
      }
      return next(error);
    }
  }
);

app.get("/api/leaderboard", async (req, res, next) => {
  try {
    const users = await User.aggregate([
      { $addFields: { points: { $ifNull: ["$points", 0] } } },
      { $sort: { points: -1, createdAt: 1, _id: 1 } },
      { $limit: 50 },
      {
        $project: {
          fullName: 1,
          username: 1,
          avatarUrl: 1,
          points: 1,
          skills: 1
        }
      }
    ]);

    return res.status(200).json(users.map((user, index) => ({
      rank: index + 1,
      fullName: user.fullName,
      username: user.username,
      avatarUrl: user.avatarUrl,
      points: user.points,
      skills: user.skills
    })));
  } catch (error) {
    return next(error);
  }
});

app.use((req, res) => {
  res.status(404).json({
    message: "İstenen API uç noktası bulunamadı."
  });
});

app.use((error, req, res, next) => {
  if (error instanceof multer.MulterError) {
    const isFileTooLarge = error.code === "LIMIT_FILE_SIZE";
    const isCvUpload = req.path === "/api/users/cv";
    const fileType = isCvUpload ? "CV" : "Avatar";
    return res.status(isFileTooLarge ? 413 : 400).json({
      message: isFileTooLarge
        ? `${fileType} dosyası 5 MB sınırını aşamaz.`
        : `${fileType} yükleme isteği geçersiz.`
    });
  }

  console.error(error);
  res.status(500).json({
    message: "Sunucu hatası oluştu.",
    error: error.message
  });
});

async function startServer() {
  if (!process.env.MONGODB_URI || process.env.MONGODB_URI.includes("<username>")) {
    throw new Error("MONGODB_URI .env dosyasinda gecerli bir MongoDB Atlas baglanti adresi olmali.");
  }

  await mongoose.connect(process.env.MONGODB_URI, {
    maxPoolSize: 50,
    serverSelectionTimeoutMS: 5000
  });
  app.listen(PORT, () => {
    console.log(`Kodetrix API ${PORT} portunda calisiyor.`);
  });
}

startServer().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
