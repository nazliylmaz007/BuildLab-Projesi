const mongoose = require("mongoose");

const postSchema = new mongoose.Schema(
  {
    author: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true
    },
    content: {
      type: String,
      default: "",
      trim: true
    },
    codeSnippet: {
      type: String,
      default: ""
    },
    codeLanguage: {
      type: String,
      trim: true,
      default: ""
    },
    imageUrl: {
      type: String,
      default: ""
    },
    imageUrls: { type: [String], default: [] },
    location: { type: String, default: "", maxlength: 100 },
    taggedUsers: [{ type: mongoose.Schema.Types.ObjectId, ref: "User" }],
    visibility: { type: String, enum: ["public", "followers", "private"], default: "public" },
    commentsEnabled: { type: Boolean, default: true },
    status: { type: String, enum: ["published", "draft"], default: "published" },
    attachments: [{
      name: { type: String, required: true },
      url: { type: String, required: true },
      mimeType: { type: String, default: "application/octet-stream" },
      size: { type: Number, default: 0 }
    }],
    tags: {
      type: [String],
      default: []
    },
    likes: [{
      type: mongoose.Schema.Types.ObjectId,
      ref: "User"
    }],
    comments: [{
      parentId: { type: mongoose.Schema.Types.ObjectId, default: null },
      likes: [{ type: mongoose.Schema.Types.ObjectId, ref: "User" }],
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
    }]
  },
  { timestamps: true }
);

postSchema.index({ createdAt: -1 });
postSchema.index({ tags: 1 });

module.exports = mongoose.model("Post", postSchema);
