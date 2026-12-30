const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  token: { type: String, required: true, unique: true },
  updatedAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('PushToken', schema);
