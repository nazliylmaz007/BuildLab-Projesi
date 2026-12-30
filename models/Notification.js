const mongoose = require("mongoose");

const notificationSchema = new mongoose.Schema(
  {
    recipient: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true, index: true },
    actor: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true },
    type: { type: String, enum: ["like", "comment", "message", "follow"], required: true },
    post: { type: mongoose.Schema.Types.ObjectId, ref: "Post", default: null },
    conversation: { type: mongoose.Schema.Types.ObjectId, ref: "Conversation", default: null },
    messageId: { type: mongoose.Schema.Types.ObjectId, ref: "Message", default: null },
    message: { type: String, default: "" },
    readAt: { type: Date, default: null },
    createdAt: { type: Date, default: Date.now, index: true },
  },
  { timestamps: false },
);

notificationSchema.index({ recipient: 1, createdAt: -1 });

module.exports = mongoose.model("Notification", notificationSchema);
