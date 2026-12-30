const jwt = require('jsonwebtoken');
const PushToken = require('../models/PushToken');

let cached;
function credentials() {
  try {
    const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
    if (!raw) return null;
    const account = JSON.parse(raw);
    return account.client_email && account.private_key && account.project_id ? account : null;
  } catch { return null; }
}

async function accessToken(account) {
  if (cached && cached.email === account.client_email && cached.expires > Date.now() + 60000) return cached.token;
  const now = Math.floor(Date.now() / 1000);
  const assertion = jwt.sign({ iss: account.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 }, account.private_key, { algorithm: 'RS256' });
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) throw new Error('FCM authentication failed');
  const data = await response.json();
  cached = { email: account.client_email, token: data.access_token, expires: Date.now() + data.expires_in * 1000 };
  return cached.token;
}

async function sendMessagePush(userId, conversationId, senderName) {
  const account = credentials();
  if (!account) return;
  const devices = await PushToken.find({ user: userId }).lean();
  if (!devices.length) return;
  const token = await accessToken(account);
  await Promise.all(devices.map(async device => {
    const response = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(account.project_id)}/messages:send`, {
      method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: { token: device.token,
        notification: { title: senderName || 'Karina', body: 'Sana yeni bir mesaj gönderdi.' },
        webpush: { fcm_options: { link: 'https://kariyer-app-d5a6f.web.app/' } },
        data: { type: 'message', conversationId: String(conversationId), senderName: String(senderName || 'Karina') },
      } }), signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) {
      const body = await response.json().catch(() => ({}));
      const invalid = body.error?.details?.some(d => d.errorCode === 'UNREGISTERED');
      if (invalid) await PushToken.deleteOne({ _id: device._id });
      else throw new Error('FCM delivery failed');
    }
  }));
}

module.exports = { sendMessagePush, isPushConfigured: () => Boolean(credentials()) };
