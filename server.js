require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const auth = require("./middleware/auth");
const Career = require("./models/Career");
const Event = require("./models/Event");
const Post = require("./models/Post");
const Project = require("./models/Project");
const User = require("./models/User");

const app = express();
const PORT = process.env.PORT || 5000;

app.use(cors());
app.use(express.json());

function getPublicUser(user) {
  const publicUser = user.toObject();
  delete publicUser.password;
  return publicUser;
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
      const escapedSearch = search.trim().replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      const searchPattern = new RegExp(escapedSearch, "i");
      filter.$or = [
        { fullName: searchPattern },
        { username: searchPattern }
      ];
    }

    const users = await User.find(filter).select("-password");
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
      .select("-password")
      .populate("followers", "fullName username role")
      .populate("following", "fullName username role");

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

    return res.status(200).json({ following: !alreadyFollowing });
  } catch (error) {
    return next(error);
  }
});

app.get("/api/health", (req, res) => {
  const databaseConnected = mongoose.connection.readyState === 1;

  res.status(databaseConnected ? 200 : 503).json({
    status: databaseConnected ? "healthy" : "degraded",
    database: databaseConnected ? "connected" : "disconnected",
    timestamp: new Date().toISOString()
  });
});

app.get("/api/careers", async (req, res, next) => {
  try {
    const careers = await Career.find().sort({ title: 1 });
    res.status(200).json(careers);
  } catch (error) {
    next(error);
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

    const career = await Career.findById(id);
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }

    const events = await Event.find({ careerId: career._id })
      .sort({ startDate: 1 })
      .populate("careerId");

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

    const career = await Career.findOne(query);
    if (!career) {
      return res.status(404).json({
        message: "Kariyer bulunamadı."
      });
    }

    const events = await Event.find({ careerId: career._id })
      .sort({ startDate: 1 })
      .populate("careerId");

    res.status(200).json({
      career,
      events
    });
  } catch (error) {
    next(error);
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
      .populate("careerId");

    res.status(200).json(events);
  } catch (error) {
    next(error);
  }
});

app.get("/api/posts", async (req, res, next) => {
  try {
    const { tag } = req.query;
    const filter = {};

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
      .populate("author", "fullName username role")
      .populate("comments.user", "fullName username");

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
    if (likeIndex === -1) {
      post.likes.push(req.userId);
    } else {
      post.likes.splice(likeIndex, 1);
    }

    await post.save();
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
    const filter = {};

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
      .populate("owner", "fullName username role")
      .populate("collaborators", "fullName username role");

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
    }

    await project.save();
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
    if (likeIndex === -1) {
      project.likes.push(req.userId);
    } else {
      project.likes.splice(likeIndex, 1);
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
    await project.populate("comments.user", "fullName username role");
    return res.status(201).json({ comments: project.comments });
  } catch (error) {
    if (error.name === "ValidationError" || error.name === "CastError") {
      return res.status(400).json({ message: error.message });
    }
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
      "lookingForTeam"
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

app.use((req, res) => {
  res.status(404).json({
    message: "İstenen API uç noktası bulunamadı."
  });
});

app.use((error, req, res, next) => {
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

  await mongoose.connect(process.env.MONGODB_URI);
  app.listen(PORT, () => {
    console.log(`Kodetrix API ${PORT} portunda calisiyor.`);
  });
}

startServer().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
