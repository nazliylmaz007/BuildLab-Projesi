const mongoose = require("mongoose");

const userSchema = new mongoose.Schema(
  {
    fullName: {
      type: String,
      required: true,
      trim: true
    },
    username: {
      type: String,
      required: true,
      trim: true,
      lowercase: true
    },
    email: {
      type: String,
      required: true,
      trim: true,
      lowercase: true
    },
    password: {
      type: String,
      required: function () {
        return !this.githubId && !this.googleId;
      },
      minlength: 6
    },
    githubId: {
      type: String,
      unique: true,
      sparse: true
    },
    googleId: {
      type: String,
      unique: true,
      sparse: true
    },
    role: {
      type: String,
      enum: ["student", "developer", "mentor"],
      default: "developer"
    },
    title: {
      type: String,
      trim: true,
      maxlength: 80,
      default: ""
    },
    skills: {
      type: [String],
      default: []
    },
    bio: {
      type: String,
      trim: true,
      maxlength: 300,
      default: ""
    },
    avatarUrl: {
      type: String,
      default: ""
    },
    githubUrl: {
      type: String,
      trim: true,
      default: ""
    },
    linkedinUrl: {
      type: String,
      trim: true,
      default: ""
    },
    cvUrl: {
      type: String,
      default: ""
    },
    phone: {
      type: String,
      trim: true,
      default: ""
    },
    portfolioUrl: {
      type: String,
      trim: true,
      default: ""
    },
    followers: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    following: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    blockedUsers: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    colorBlindMode: {
      type: String,
      enum: ["none", "protanopia", "deuteranopia", "tritanopia"],
      default: "none"
    },
    theme: {
      type: String,
      enum: ["light", "dark", "system"],
      default: "dark"
    },
    fontSize: {
      type: String,
      enum: ["normal", "large", "xlarge"],
      default: "normal"
    },
    highContrast: {
      type: Boolean,
      default: false
    },
    isPrivateAccount: {
      type: Boolean,
      default: false
    },
    notificationPreferences: {
      likes: {
        type: Boolean,
        default: true
      },
      comments: {
        type: Boolean,
        default: true
      },
      follows: {
        type: Boolean,
        default: true
      },
      labInvites: {
        type: Boolean,
        default: true
      },
      messages: {
        type: Boolean,
        default: true
      }
    },
    points: {
      type: Number,
      default: 0
    },
    completedChallenges: [{
      type: mongoose.Schema.Types.ObjectId
    }]
  },
  { timestamps: true }
);

userSchema.index({ username: 1 }, { unique: true });
userSchema.index({ email: 1 }, { unique: true });
userSchema.index({ points: -1 });

module.exports = mongoose.model("User", userSchema);
