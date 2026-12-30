const mongoose = require("mongoose");

const messageSchema = new mongoose.Schema(
  {
    conversation: { type: mongoose.Schema.Types.ObjectId, ref: "Conversation", required: true, index: true },
    sender: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true },
    text: { type: String, required: function () { return !this.deletedAt; }, trim: true, maxlength: 2000 },
    deletedAt: { type: Date, default: null },
    hiddenFor: [{ type: mongoose.Schema.Types.ObjectId, ref: "User" }],
    readAt: { type: Date, default: null },
  },
  { timestamps: true },
);

messageSchema.index({ conversation: 1, createdAt: 1 });
messageSchema.index({ conversation: 1, readAt: 1, sender: 1 });

module.exports = mongoose.model("Message", messageSchema);
