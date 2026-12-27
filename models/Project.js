const mongoose = require("mongoose");

const projectSchema = new mongoose.Schema(
  {
    title: {
      type: String,
      required: true,
      trim: true
    },
    description: {
      type: String,
      required: true
    },
    type: {
      type: String,
      enum: ["project", "lab"],
      default: "project"
    },
    techStack: {
      type: [String],
      default: []
    },
    repoUrl: {
      type: String,
      trim: true
    },
    liveUrl: {
      type: String,
      trim: true
    },
    coverImageUrl: {
      type: String,
      default: ""
    },
    attachments: [{
      name: { type: String, required: true },
      mimeType: { type: String, required: true },
      size: { type: Number, required: true },
      dataBase64: { type: String, required: true }
    }],
    topic: {
      type: String,
      trim: true,
      default: ""
    },
    difficulty: {
      type: String,
      enum: ["beginner", "intermediate", "advanced"],
      default: "beginner"
    },
    introContent: {
      type: String,
      default: ""
    },
    challenges: [{
      title: {
        type: String,
        required: true
      },
      instruction: {
        type: String,
        required: true
      },
      starterCode: {
        type: String,
        default: ""
      },
      expectedOutput: {
        type: String,
        default: ""
      },
      rewardPoints: {
        type: Number,
        default: 20
      }
    }],
    owner: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true
    },
    collaborators: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    lookingForTeam: {
      type: Boolean,
      default: false
    },
    likes: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    comments: [{
      user: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User"
      },
      text: {
        type: String,
        required: true
      },
      createdAt: {
        type: Date,
        default: Date.now
      }
    }],
    tasks: [{
      title: {
        type: String,
        required: true,
        trim: true
      },
      description: {
        type: String,
        default: ""
      },
      status: {
        type: String,
        enum: ["todo", "in_progress", "done"],
        default: "todo"
      },
      assignedTo: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User"
      },
      createdBy: {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
        required: true
      },
      createdAt: {
        type: Date,
        default: Date.now
      }
    }]
  },
  { timestamps: true }
);

projectSchema.index({ type: 1 });
projectSchema.index({ createdAt: -1 });

module.exports = mongoose.model("Project", projectSchema);
