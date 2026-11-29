require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");
const Career = require("./models/Career");
const Event = require("./models/Event");

const app = express();
const PORT = process.env.PORT || 5000;

app.use(cors());
app.use(express.json());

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
