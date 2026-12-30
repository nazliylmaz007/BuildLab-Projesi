const mongoose = require("mongoose");
const reportSchema = new mongoose.Schema({
  reporter: { type: mongoose.Schema.Types.ObjectId, ref: "User", required: true },
  targetUser: { type: mongoose.Schema.Types.ObjectId, ref: "User", default: null },
  post: { type: mongoose.Schema.Types.ObjectId, ref: "Post", default: null },
  reason: { type: String, required: true, maxlength: 100 },
  detail: { type: String, default: "", maxlength: 2000 },
}, { timestamps: true });
module.exports = mongoose.model("Report", reportSchema);
