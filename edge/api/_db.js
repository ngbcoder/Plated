const { neon } = require('@neondatabase/serverless');

const sql = neon(process.env.DATABASE_URL || '');

async function ensureHouseholdTables() {
  await sql`
    CREATE TABLE IF NOT EXISTS household_members (
      household_id TEXT NOT NULL,
      user_id TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'member',
      joined_at BIGINT NOT NULL,
      PRIMARY KEY (household_id, user_id)
    );
  `;
  await sql`
    CREATE TABLE IF NOT EXISTS household_invites (
      code_hash TEXT PRIMARY KEY,
      household_id TEXT NOT NULL,
      created_by TEXT NOT NULL,
      expires_at BIGINT NOT NULL,
      used_at BIGINT
    );
  `;
}

async function householdMembers(householdId) {
  return sql`
    SELECT user_id, role FROM household_members WHERE household_id = ${householdId};
  `;
}

/**
 * Returns true when userId belongs to the household. A household with no
 * members yet is claimed by the first authenticated caller (as owner) so
 * pre-membership data (e.g. the mobile app's default household) stays
 * reachable by its owner instead of locking everyone out.
 */
async function ensureMemberOrClaim(householdId, userId) {
  await ensureHouseholdTables();
  const rows = await householdMembers(householdId);
  if (rows.length === 0) {
    await sql`
      INSERT INTO household_members (household_id, user_id, role, joined_at)
      VALUES (${householdId}, ${userId}, 'owner', ${Date.now()})
      ON CONFLICT (household_id, user_id) DO NOTHING;
    `;
    return true;
  }
  return rows.some((r) => r.user_id === userId);
}

module.exports = { sql, ensureHouseholdTables, householdMembers, ensureMemberOrClaim };
