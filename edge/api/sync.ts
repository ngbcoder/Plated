import { Redis } from '@upstash/redis';
import { Ratelimit } from '@upstash/ratelimit';
import { jwtVerify, createRemoteJWKSet } from 'jose';

// Initialize Upstash Redis client
const redis = new Redis({
  url: process.env.UPSTASH_REDIS_REST_URL || '',
  token: process.env.UPSTASH_REDIS_REST_TOKEN || '',
});

// Rate limiter: 100 requests per 60 seconds per user
const ratelimit = new Ratelimit({
  redis: redis,
  limiter: Ratelimit.slidingWindow(100, '60 s'),
  analytics: true,
  prefix: 'plated_ratelimit',
});

// Supabase / Firebase JWT public JWKS verification setup
const JWKS_URL = process.env.JWT_JWKS_URL || 'https://your-auth-provider.com/.well-known/jwks.json';
const JWKS = createRemoteJWKSet(new URL(JWKS_URL));

export default async function handler(req: any, res: any) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', ['POST']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  try {
    // 1. JWT Authentication Guard
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Missing or invalid Authorization Bearer token' });
    }
    const token = authHeader.split(' ')[1];

    let userId = 'anonymous';
    try {
      const { payload } = await jwtVerify(token, JWKS, {
        issuer: process.env.JWT_ISSUER,
        audience: process.env.JWT_AUDIENCE,
      });
      userId = payload.sub || 'anonymous';
    } catch (authErr) {
      // Allow local development fallback if configured
      if (process.env.NODE_ENV !== 'production' && token === 'dev-secret-token') {
        userId = 'dev-user';
      } else {
        return res.status(403).json({ error: 'Invalid or expired JWT token', details: String(authErr) });
      }
    }

    // 2. Upstash Rate Limit Guard
    const { success, limit, remaining, reset } = await ratelimit.limit(userId);
    res.setHeader('X-RateLimit-Limit', limit.toString());
    res.setHeader('X-RateLimit-Remaining', remaining.toString());
    res.setHeader('X-RateLimit-Reset', reset.toString());

    if (!success) {
      return res.status(429).json({ error: 'Rate limit exceeded. Please try again later.' });
    }

    // 3. Parse Request Body
    const { householdId, lastSyncAt = 0, mutations = [] } = req.body || {};
    if (!householdId) {
      return res.status(400).json({ error: 'Missing householdId in sync request' });
    }

    const serverTime = Date.now();

    // 4. Process Client Outbox Mutations (Last-Write-Wins)
    const householdRecipesKey = `household:${householdId}:recipes`;
    for (const mutation of mutations) {
      const { entityId, payloadJson, updatedAt } = mutation;
      if (!entityId || !payloadJson) continue;

      // Check existing entity timestamp in Redis
      const existingRaw = await redis.hget(householdRecipesKey, entityId);
      let existingUpdatedAt = 0;
      if (existingRaw) {
        try {
          const parsed = typeof existingRaw === 'string' ? JSON.parse(existingRaw) : existingRaw;
          existingUpdatedAt = parsed.updatedAt || 0;
        } catch (_) {}
      }

      // Last-Write-Wins conflict resolution
      if ((updatedAt || serverTime) >= existingUpdatedAt) {
        const entityData = {
          ...JSON.parse(payloadJson),
          updatedAt: updatedAt || serverTime,
        };
        await redis.hset(householdRecipesKey, { [entityId]: JSON.stringify(entityData) });
      }
    }

    // 5. Generate Delta Response (filter updatedAt > lastSyncAt)
    const allRecipesHash = await redis.hgetall(householdRecipesKey) || {};
    const deltaRecipes = [];

    for (const [id, rawVal] of Object.entries(allRecipesHash)) {
      try {
        const recipeObj = typeof rawVal === 'string' ? JSON.parse(rawVal) : rawVal;
        if ((recipeObj.updatedAt || 0) > lastSyncAt) {
          deltaRecipes.push(recipeObj);
        }
      } catch (_) {}
    }

    return res.status(200).json({
      serverTime,
      recipes: deltaRecipes,
      acknowledgedMutations: mutations.map((m: any) => m.mutationId).filter(Boolean),
    });
  } catch (err) {
    console.error('Sync error:', err);
    return res.status(500).json({ error: 'Internal server error during synchronization', details: String(err) });
  }
}
