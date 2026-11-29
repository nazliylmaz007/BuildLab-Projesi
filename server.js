require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const Career = require("./models/Career");
const Event = require("./models/Event");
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
