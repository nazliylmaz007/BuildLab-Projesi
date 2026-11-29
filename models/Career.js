const mongoose = require("mongoose");

const careerSchema = new mongoose.Schema(
  {
    title: {
      type: String,
      required: true,
      trim: true
    },
    slug: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true
    },
    description: {
      type: String,
      required: true,
      trim: true
    },
    skills: {
      type: [String],
      default: []
    },
    roadmap: {
      type: [String],
      default: []
    },
    icon: {
      type: String,
      trim: true
    },
    applicants: [{
      user: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User"
      },
      note: {
        type: String,
        default: ""
      },
      appliedAt: {
        type: Date,
        default: Date.now
      }
    }]
  },
  { timestamps: true }
);

module.exports = mongoose.model("Career", careerSchema);
