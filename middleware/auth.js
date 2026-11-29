const jwt = require("jsonwebtoken");
const mongoose = require("mongoose");

function auth(req, res, next) {
  const authorization = req.get("Authorization");
  const match = typeof authorization === "string"
    ? authorization.match(/^Bearer\s+(.+)$/i)
    : null;

  if (!match) {
    return res.status(401).json({
      message: "Geçerli bir Bearer token gereklidir."
    });
  }

  if (!process.env.JWT_SECRET) {
    return res.status(500).json({
      message: "JWT_SECRET ortam değişkeni tanımlanmamış."
    });
  }

  let payload;
  try {
    payload = jwt.verify(match[1], process.env.JWT_SECRET);
  } catch (error) {
    return res.status(401).json({
      message: "Geçersiz veya süresi dolmuş token."
    });
  }

  if (
    !payload ||
    typeof payload !== "object" ||
    typeof payload.userId !== "string" ||
    !mongoose.isValidObjectId(payload.userId)
  ) {
    return res.status(401).json({
      message: "Geçersiz veya süresi dolmuş token."
    });
  }

  req.userId = payload.userId;
  return next();
}

module.exports = auth;
