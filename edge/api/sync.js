const { authenticate } = require('./_auth');
const { sql, ensureMemberOrClaim } = require('./_db');

async function checkRateLimit(userId) {
  const now = Date.now();
  const windowMs = 60000;
  const maxRequests = 100;
  const resetAt = now + windowMs;

  await sql`
    CREATE TABLE IF NOT EXISTS rate_limits (
      key TEXT PRIMARY KEY,
      count INTEGER NOT NULL,
      reset_at BIGINT NOT NULL
    );
  `;

  const rows = await sql`SELECT count, reset_at FROM rate_limits WHERE key = ${userId}`;
  if (rows.length === 0 || Number(rows[0].reset_at) < now) {
    await sql`
      INSERT INTO rate_limits (key, count, reset_at)
      VALUES (${userId}, 1, ${resetAt})
      ON CONFLICT (key) DO UPDATE SET count = 1, reset_at = EXCLUDED.reset_at;
    `;
    return {
      success: true,
      limit: maxRequests,
      remaining: maxRequests - 1,
      reset: resetAt,
    };
  } else {
    const currentCount = Number(rows[0].count);
    if (currentCount >= maxRequests) {
      return {
        success: false,
        limit: maxRequests,
        remaining: 0,
        reset: Number(rows[0].reset_at),
      };
    }
    await sql`UPDATE rate_limits SET count = count + 1 WHERE key = ${userId}`;
    return {
      success: true,
      limit: maxRequests,
      remaining: maxRequests - currentCount - 1,
      reset: Number(rows[0].reset_at),
    };
  }
}

// The web app shares this deployment (same origin by default), but a
// locally-run web dev server may call the deployed API cross-origin
// with an Authorization header, so answer CORS preflights and echo an
// allowed Origin. Native mobile clients ignore these headers.
// Override the allow-list with CORS_ALLOWED_ORIGINS (comma-separated).
const CORS_ORIGINS = (process.env.CORS_ALLOWED_ORIGINS ||
  'https://castironapp.vercel.app,http://localhost:3000')
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean);

function applyCors(req, res) {
  const origin = req.headers.origin;
  if (origin && CORS_ORIGINS.includes(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Vary', 'Origin');
  }
}

module.exports = async function handler(req, res) {
  applyCors(req, res);
  if (req.method === 'OPTIONS') {
    res.setHeader('Access-Control-Allow-Methods', 'POST');
    res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
    res.setHeader('Access-Control-Max-Age', '86400');
    return res.status(204).end();
  }
  if (req.method !== 'POST') {
    res.setHeader('Allow', ['POST']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  try {
    const auth = await authenticate(req);
    if (auth.error || auth.status) {
      return res.status(auth.status).json(auth.body);
    }
    const userId = auth.userId;

    const { success, limit, remaining, reset } = await checkRateLimit(userId);
    res.setHeader('X-RateLimit-Limit', limit.toString());
    res.setHeader('X-RateLimit-Remaining', remaining.toString());
    res.setHeader('X-RateLimit-Reset', reset.toString());

    if (!success) {
      return res
          .status(429)
          .json({ error: 'Rate limit exceeded. Please try again later.' });
    }

    const { householdId, lastSyncAt = 0, mutations = [] } = req.body || {};
    if (!householdId) {
      return res.status(400).json({ error: 'Missing householdId in sync request' });
    }

    // Household authorization: only members may sync a household. A
    // household with no members yet is claimed by its first caller.
    const isMember = await ensureMemberOrClaim(householdId, userId);
    if (!isMember) {
      return res.status(403).json({ error: 'Not a member of this household' });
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

    await sql`
      CREATE TABLE IF NOT EXISTS grocery_items (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        recipe_id TEXT,
        name TEXT NOT NULL,
        quantity REAL DEFAULT 1,
        unit TEXT DEFAULT '',
        aisle TEXT DEFAULT 'Other',
        is_checked BOOLEAN DEFAULT FALSE,
        sort_order INTEGER DEFAULT 0,
        updated_at BIGINT NOT NULL,
        deleted_at BIGINT
      );
    `;
    await sql`
      CREATE TABLE IF NOT EXISTS pantry_items (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        name TEXT NOT NULL,
        quantity REAL DEFAULT 1,
        unit TEXT DEFAULT '',
        storage_zone TEXT DEFAULT 'cupboard',
        expiration_date TEXT,
        barcode TEXT,
        updated_at BIGINT NOT NULL,
        deleted_at BIGINT
      );
    `;
    await sql`
      CREATE TABLE IF NOT EXISTS meal_plans (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        recipe_id TEXT,
        custom_title TEXT,
        date TEXT NOT NULL,
        slot_type TEXT NOT NULL,
        servings INTEGER DEFAULT 4,
        updated_at BIGINT NOT NULL,
        deleted_at BIGINT
      );
    `;

    for (const mutation of mutations) {
      const { entityType, entityId, payloadJson, updatedAt } = mutation;
      if (!entityId || !payloadJson) continue;

      const p = JSON.parse(payloadJson);
      const incomingUpdated = updatedAt || serverTime;

      if (entityType === 'grocery') {
        const existingG = await sql`SELECT updated_at FROM grocery_items WHERE id = ${entityId}`;
        const existingGAt = existingG.length > 0 ? Number(existingG[0].updated_at) : 0;
        if (incomingUpdated >= existingGAt) {
          await sql`
            INSERT INTO grocery_items (
              id, household_id, recipe_id, name, quantity, unit, aisle, is_checked, sort_order, updated_at, deleted_at
            ) VALUES (
              ${entityId}, ${householdId}, ${p.recipeId || null}, ${p.name || 'Item'}, ${p.quantity ?? 1},
              ${p.unit || ''}, ${p.aisle || 'Other'}, ${p.isChecked || false}, ${p.sortOrder || 0},
              ${incomingUpdated}, ${p.deletedAt || null}
            )
            ON CONFLICT (id) DO UPDATE SET
              household_id = EXCLUDED.household_id,
              recipe_id = EXCLUDED.recipe_id,
              name = EXCLUDED.name,
              quantity = EXCLUDED.quantity,
              unit = EXCLUDED.unit,
              aisle = EXCLUDED.aisle,
              is_checked = EXCLUDED.is_checked,
              sort_order = EXCLUDED.sort_order,
              updated_at = EXCLUDED.updated_at,
              deleted_at = EXCLUDED.deleted_at;
          `;
        }
        continue;
      }

      if (entityType === 'pantry') {
        const existingP = await sql`SELECT updated_at FROM pantry_items WHERE id = ${entityId}`;
        const existingPAt = existingP.length > 0 ? Number(existingP[0].updated_at) : 0;
        if (incomingUpdated >= existingPAt) {
          await sql`
            INSERT INTO pantry_items (
              id, household_id, name, quantity, unit, storage_zone, expiration_date, barcode, updated_at, deleted_at
            ) VALUES (
              ${entityId}, ${householdId}, ${p.name || 'Item'}, ${p.quantity ?? 1},
              ${p.unit || ''}, ${p.storageZone || 'cupboard'}, ${p.expirationDate || null},
              ${p.barcode || null}, ${incomingUpdated}, ${p.deletedAt || null}
            )
            ON CONFLICT (id) DO UPDATE SET
              household_id = EXCLUDED.household_id,
              name = EXCLUDED.name,
              quantity = EXCLUDED.quantity,
              unit = EXCLUDED.unit,
              storage_zone = EXCLUDED.storage_zone,
              expiration_date = EXCLUDED.expiration_date,
              barcode = EXCLUDED.barcode,
              updated_at = EXCLUDED.updated_at,
              deleted_at = EXCLUDED.deleted_at;
          `;
        }
        continue;
      }

      if (entityType === 'mealPlan') {
        const existingM = await sql`SELECT updated_at FROM meal_plans WHERE id = ${entityId}`;
        const existingMAt = existingM.length > 0 ? Number(existingM[0].updated_at) : 0;
        if (incomingUpdated >= existingMAt) {
          await sql`
            INSERT INTO meal_plans (
              id, household_id, recipe_id, custom_title, date, slot_type, servings, updated_at, deleted_at
            ) VALUES (
              ${entityId}, ${householdId}, ${p.recipeId || null}, ${p.customTitle || null},
              ${p.date || ''}, ${p.slotType || 'dinner'}, ${p.servings || 4},
              ${incomingUpdated}, ${p.deletedAt || null}
            )
            ON CONFLICT (id) DO UPDATE SET
              household_id = EXCLUDED.household_id,
              recipe_id = EXCLUDED.recipe_id,
              custom_title = EXCLUDED.custom_title,
              date = EXCLUDED.date,
              slot_type = EXCLUDED.slot_type,
              servings = EXCLUDED.servings,
              updated_at = EXCLUDED.updated_at,
              deleted_at = EXCLUDED.deleted_at;
          `;
        }
        continue;
      }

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

    const groceryRows = await sql`
      SELECT * FROM grocery_items
      WHERE household_id = ${householdId} AND updated_at > ${lastSyncAt};
    `;
    const groceries = groceryRows.map((r) => ({
      id: r.id,
      householdId: r.household_id,
      recipeId: r.recipe_id,
      name: r.name,
      quantity: r.quantity != null ? Number(r.quantity) : 1,
      unit: r.unit,
      aisle: r.aisle,
      isChecked: r.is_checked,
      sortOrder: r.sort_order,
      updatedAt: Number(r.updated_at),
      deletedAt: r.deleted_at ? Number(r.deleted_at) : null,
    }));

    const pantryRows = await sql`
      SELECT * FROM pantry_items
      WHERE household_id = ${householdId} AND updated_at > ${lastSyncAt};
    `;
    const pantryItems = pantryRows.map((r) => ({
      id: r.id,
      householdId: r.household_id,
      name: r.name,
      quantity: r.quantity != null ? Number(r.quantity) : 1,
      unit: r.unit,
      storageZone: r.storage_zone,
      expirationDate: r.expiration_date,
      barcode: r.barcode,
      updatedAt: Number(r.updated_at),
      deletedAt: r.deleted_at ? Number(r.deleted_at) : null,
    }));

    const mealPlanRows = await sql`
      SELECT * FROM meal_plans
      WHERE household_id = ${householdId} AND updated_at > ${lastSyncAt};
    `;
    const mealPlans = mealPlanRows.map((r) => ({
      id: r.id,
      householdId: r.household_id,
      recipeId: r.recipe_id,
      customTitle: r.custom_title,
      date: r.date,
      slotType: r.slot_type,
      servings: r.servings,
      updatedAt: Number(r.updated_at),
      deletedAt: r.deleted_at ? Number(r.deleted_at) : null,
    }));

    return res.status(200).json({
      serverTime,
      recipes: deltaRecipes,
      groceries,
      pantryItems,
      mealPlans,
      acknowledgedMutations: mutations.map((m) => m.mutationId).filter(Boolean),
    });
  } catch (err) {
    console.error('Sync error:', err);
    return res.status(500).json({ error: 'Internal server error during synchronization', details: String(err) });
  }
};
