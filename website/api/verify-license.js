const crypto = require('crypto');

module.exports = async function handler(req, res) {
  // CORS — allow Mirror.app to call this from anywhere
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ valid: false, error: 'method not allowed' });
  }

  const { license } = req.body || {};
  if (!license || typeof license !== 'string') {
    return res.status(400).json({ valid: false, error: 'missing license' });
  }

  const secret = process.env.LICENSE_SECRET;
  if (!secret) {
    return res.status(500).json({ valid: false, error: 'server misconfigured' });
  }

  const parts = license.split('.');
  if (parts.length !== 2) {
    return res.status(200).json({ valid: false, error: 'malformed license' });
  }

  const [payloadB64, signature] = parts;

  const expected = crypto
    .createHmac('sha256', secret)
    .update(payloadB64)
    .digest('base64url');

  // Constant-time signature comparison
  let signatureValid = false;
  try {
    const sigBuf = Buffer.from(signature, 'base64url');
    const expBuf = Buffer.from(expected, 'base64url');
    if (sigBuf.length === expBuf.length) {
      signatureValid = crypto.timingSafeEqual(sigBuf, expBuf);
    }
  } catch (e) {
    signatureValid = false;
  }

  if (!signatureValid) {
    return res.status(200).json({ valid: false, error: 'bad signature' });
  }

  let payload;
  try {
    const json = Buffer.from(payloadB64, 'base64url').toString('utf-8');
    payload = JSON.parse(json);
  } catch (e) {
    return res.status(200).json({ valid: false, error: 'unparseable payload' });
  }

  const now = Math.floor(Date.now() / 1000);
  if (payload.exp && payload.exp < now) {
    return res.status(200).json({ valid: false, error: 'expired' });
  }

  if (payload.type !== 'pro') {
    return res.status(200).json({ valid: false, error: 'wrong type' });
  }

  return res.status(200).json({
    valid: true,
    customer: payload.sub,
    expires: payload.exp,
  });
};
