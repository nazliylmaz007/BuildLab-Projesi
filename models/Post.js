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
      required: true,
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
    attachments: [{
      name: { type: String, required: true },
      mimeType: { type: String, required: true },
      size: { type: Number, required: true },
      dataBase64: { type: String, required: true }
    }],
    tags: {
      type: [String],
      default: []
    },
    visibility: {
      type: String,
      enum: ["public", "followers", "private"],
      default: "public"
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
    }]
  },
  { timestamps: true }
);

postSchema.index({ createdAt: -1 });
postSchema.index({ tags: 1 });

module.exports = mongoose.model("Post", postSchema);
