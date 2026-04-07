const crypto = require('crypto');

/**
 * Admin-only endpoint to issue a Mirror Pro license.
 *
 * POST /api/issue-license
 * Headers: x-admin-key: <ADMIN_KEY>
 * Body: { "email": "customer@example.com", "days": 365 }
 *
 * Response: { "license": "...", "payload": {...}, "expires_at": "..." }
 */
module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'method not allowed' });
  }

  const expectedAdminKey = process.env.ADMIN_KEY;
  const providedKey = req.headers['x-admin-key'];

  if (!expectedAdminKey || providedKey !== expectedAdminKey) {
    return res.status(403).json({ error: 'unauthorized' });
  }

  const { email, days } = req.body || {};

  if (!email || typeof email !== 'string') {
    return res.status(400).json({ error: 'missing email' });
  }

  const secret = process.env.LICENSE_SECRET;
  if (!secret) {
    return res.status(500).json({ error: 'server misconfigured' });
  }

  const lifespanDays = typeof days === 'number' && days > 0 ? days : 365;

  const now = Math.floor(Date.now() / 1000);
  const payload = {
    sub: email,
    iat: now,
    exp: now + lifespanDays * 24 * 60 * 60,
    type: 'pro',
  };

  const payloadB64 = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const signature = crypto
    .createHmac('sha256', secret)
    .update(payloadB64)
    .digest('base64url');

  const license = `${payloadB64}.${signature}`;

  return res.status(200).json({
    license,
    payload,
    expires_at: new Date(payload.exp * 1000).toISOString(),
  });
};
