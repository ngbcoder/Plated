const { neon } = require('@neondatabase/serverless');
const { Ratelimit } = require('@upstash/ratelimit');
const { Redis } = require('@upstash/redis');
const { jwtVerify, createRemoteJWKSet } = require('jose');

const sql = neon(process.env.DATABASE_URL || '');

const redis = new Redis({
  url: process.env.UPSTASH_REDIS_REST_URL || '',
  token: process.env.UPSTASH_REDIS_REST_TOKEN || '',
});

const ratelimit = new Ratelimit({
  redis: redis,
  limiter: Ratelimit.slidingWindow(100, '60 s'),
  analytics: true,
  prefix: 'plated_ratelimit',
});

// Neon Managed Better Auth for this deployment. JWT_JWKS_URL / JWT_ISSUER /
// JWT_AUDIENCE env vars (set in Vercel) override these defaults. Neon Auth
// signs EdDSA tokens whose iss and aud are both the auth URL origin.
const NEON_AUTH_ORIGIN = 'https://ep-ancient-darkness-aqmgruiy.neonauth.c-8.us-east-1.aws.neon.tech';
const JWKS_URL = process.env.JWT_JWKS_URL || `${NEON_AUTH_ORIGIN}/neondb/auth/.well-known/jwks.json`;
const EXPECTED_ISSUER = process.env.JWT_ISSUER || NEON_AUTH_ORIGIN;
const EXPECTED_AUDIENCE = process.env.JWT_AUDIENCE || NEON_AUTH_ORIGIN;
const JWKS = createRemoteJWKSet(new URL(JWKS_URL));

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', ['POST']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Missing or invalid Authorization Bearer token' });
    }
    const token = authHeader.split(' ')[1];

    let userId = 'anonymous';
    try {
      const { payload } = await jwtVerify(token, JWKS, {
        algorithms: ['EdDSA'],
        issuer: EXPECTED_ISSUER,
        audience: EXPECTED_AUDIENCE,
      });
      userId = payload.sub || 'anonymous';
    } catch (authErr) {
      if (process.env.NODE_ENV !== 'production' && token === 'dev-secret-token') {
        userId = 'dev-user';
      } else {
        return res.status(401).json({ error: 'Invalid or expired JWT token', details: String(authErr) });
      }
    }

    const { success, limit, remaining, reset } = await ratelimit.limit(userId);
    res.setHeader('X-RateLimit-Limit', limit.toString());
    res.setHeader('X-RateLimit-Remaining', remaining.toString());
    res.setHeader('X-RateLimit-Reset', reset.toString());

    if (!success) {
      return res.status(429).json({ error: 'Rate limit exceeded. Please try again later.' });
    }

    const { householdId, lastSyncAt = 0, mutations = [] } = req.body || {};
    if (!householdId) {
      return res.status(400).json({ error: 'Missing householdId in sync request' });
    }

    const serverTime = Date.now();

    await sql`
      CREATE TABLE IF NOT EXISTS recipes (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        title TEXT NOT NULL,
        cookbook_id TEXT,
        servings INTEGER DEFAULT 4,
        prep_time_minutes INTEGER DEFAULT 0,
        cook_time_minutes INTEGER DEFAULT 0,
        ingredients_json TEXT NOT NULL,
        instructions_json TEXT NOT NULL,
        notes TEXT,
        source_url TEXT,
        rating INTEGER DEFAULT 0,
        is_favorite BOOLEAN DEFAULT FALSE,
        updated_at BIGINT NOT NULL,
        deleted_at BIGINT
      );
    `;

    for (const mutation of mutations) {
      const { entityId, payloadJson, updatedAt } = mutation;
      if (!entityId || !payloadJson) continue;

      const p = JSON.parse(payloadJson);
      const incomingUpdated = updatedAt || serverTime;

      const existing = await sql`SELECT updated_at FROM recipes WHERE id = ${entityId}`;
      const existingUpdatedAt = existing.length > 0 ? Number(existing[0].updated_at) : 0;

      if (incomingUpdated >= existingUpdatedAt) {
        await sql`
          INSERT INTO recipes (
            id, household_id, title, cookbook_id, servings, prep_time_minutes, cook_time_minutes,
            ingredients_json, instructions_json, notes, source_url, rating, is_favorite, updated_at, deleted_at
          ) VALUES (
            ${entityId}, ${householdId}, ${p.title || 'Untitled'}, ${p.cookbookId || null}, ${p.servings || 4},
            ${p.prepTimeMinutes || 0}, ${p.cookTimeMinutes || 0}, ${p.ingredientsJson || '[]'},
            ${p.instructionsJson || '[]'}, ${p.notes || null}, ${p.sourceUrl || null}, ${p.rating || 0},
            ${p.isFavorite || false}, ${incomingUpdated}, ${p.deletedAt || null}
          )
          ON CONFLICT (id) DO UPDATE SET
            title = EXCLUDED.title,
            cookbook_id = EXCLUDED.cookbook_id,
            servings = EXCLUDED.servings,
            prep_time_minutes = EXCLUDED.prep_time_minutes,
            cook_time_minutes = EXCLUDED.cook_time_minutes,
            ingredients_json = EXCLUDED.ingredients_json,
            instructions_json = EXCLUDED.instructions_json,
            notes = EXCLUDED.notes,
            source_url = EXCLUDED.source_url,
            rating = EXCLUDED.rating,
            is_favorite = EXCLUDED.is_favorite,
            updated_at = EXCLUDED.updated_at,
            deleted_at = EXCLUDED.deleted_at;
        `;
      }
    }

    const rows = await sql`
      SELECT * FROM recipes
      WHERE household_id = ${householdId} AND updated_at > ${lastSyncAt};
    `;

    const deltaRecipes = rows.map((r) => ({
      id: r.id,
      householdId: r.household_id,
      title: r.title,
      cookbookId: r.cookbook_id,
      servings: r.servings,
      prepTimeMinutes: r.prep_time_minutes,
      cookTimeMinutes: r.cook_time_minutes,
      ingredientsJson: r.ingredients_json,
      instructionsJson: r.instructions_json,
      notes: r.notes,
      sourceUrl: r.source_url,
      rating: r.rating,
      isFavorite: r.is_favorite,
      updatedAt: Number(r.updated_at),
      deletedAt: r.deleted_at ? Number(r.deleted_at) : null,
    }));

    return res.status(200).json({
      serverTime,
      recipes: deltaRecipes,
      acknowledgedMutations: mutations.map((m) => m.mutationId).filter(Boolean),
    });
  } catch (err) {
    console.error('Sync error:', err);
    return res.status(500).json({ error: 'Internal server error during synchronization', details: String(err) });
  }
};
