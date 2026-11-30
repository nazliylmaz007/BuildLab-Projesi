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
      unique: true,
      trim: true,
      lowercase: true
    },
    email: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      lowercase: true
    },
    password: {
      type: String,
      required: true,
      minlength: 6
    },
    role: {
      type: String,
      enum: ["student", "developer", "mentor"],
      default: "developer"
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
    followers: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    following: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    colorBlindMode: {
      type: String,
      enum: ["none", "protanopia", "deuteranopia", "tritanopia"],
      default: "none"
    }
  },
  { timestamps: true }
);

module.exports = mongoose.model("User", userSchema);
