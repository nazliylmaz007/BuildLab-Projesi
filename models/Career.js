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
    postedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    },
    company: {
      type: String,
      required: true,
      trim: true
    },
    location: {
      type: String,
      default: "Uzaktan (Remote)"
    },
    employmentType: {
      type: String,
      enum: ["full-time", "part-time", "internship", "freelance"],
      default: "full-time"
    },
    requiredSkills: {
      type: [String],
      default: []
    },
    isEasyApply: {
      type: Boolean,
      default: true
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
      cvSnapshotUrl: String,
      phoneSnapshot: String,
      note: {
        type: String,
        default: ""
      },
      status: {
        type: String,
        enum: ["pending", "reviewed", "accepted", "rejected"],
        default: "pending"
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
