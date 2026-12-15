const { createHash } = require('crypto');
const { authenticate } = require('../_auth');
const { sql, ensureHouseholdTables } = require('../_db');

function hashCode(code) {
  return createHash('sha256').update(code).digest('hex');
}

// POST /api/household/join  { code }
// Redeems a single-use invite code: atomically claims it (used_at set in
// the same UPDATE that reads it), adds the caller as a household member,
// and returns the householdId so the client can full-sync from 0.
module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', ['POST']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  try {
    const auth = await authenticate(req);
    if (auth.error || auth.status) {
      return res.status(auth.status).json(auth.body);
    }

    const code = String((req.body || {}).code || '')
      .trim()
      .toUpperCase();
    if (!/^[A-Z0-9]{6}$/.test(code)) {
      return res.status(400).json({ error: 'Invalid invite code' });
    }

    await ensureHouseholdTables();
    const now = Date.now();
    const claimed = await sql`
      UPDATE household_invites SET used_at = ${now}
      WHERE code_hash = ${hashCode(code)}
        AND used_at IS NULL
        AND expires_at > ${now}
      RETURNING household_id;
    `;
    if (claimed.length === 0) {
      return res
        .status(400)
        .json({ error: 'Invalid or expired invite code' });
    }

    const householdId = claimed[0].household_id;
    await sql`
      INSERT INTO household_members (household_id, user_id, role, joined_at)
      VALUES (${householdId}, ${auth.userId}, 'member', ${now})
      ON CONFLICT (household_id, user_id) DO NOTHING;
    `;

    return res.status(200).json({ householdId, joined: true });
  } catch (err) {
    console.error('Join error:', err);
    return res
      .status(500)
      .json({ error: 'Internal server error joining household', details: String(err) });
  }
};
