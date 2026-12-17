const { authenticate } = require('./_auth');
const { sql, ensureHouseholdTables } = require('./_db');

// Slot start times (floating local time) for meal plan events.
const SLOT_TIMES = {
  breakfast: '080000',
  lunch: '123000',
  dinner: '183000',
  snack: '150000',
};

function escapeIcs(text) {
  return String(text || '')
    .replace(/\\/g, '\\\\')
    .replace(/;/g, '\\;')
    .replace(/,/g, '\\,')
    .replace(/\r?\n/g, '\\n');
}

function addHour(compact) {
  const hour = parseInt(compact.slice(0, 2), 10) + 1;
  return `${String(hour).padStart(2, '0')}${compact.slice(2)}`;
}

// GET /api/calendar/:householdId.ics  (rewritten to this function)
// Serves the household's meal plan as an iCalendar feed subscribable by
// Google Calendar / Apple Calendar. Feed clients cannot send headers,
// so auth is optional: pass ?token=<JWT> to require a valid Neon Auth
// token; without it the householdId in the URL acts as the capability.
module.exports = async function handler(req, res) {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.setHeader('Allow', ['GET', 'HEAD']);
    return res.status(405).json({ error: `Method ${req.method} Not Allowed` });
  }

  const householdId = (req.query && req.query.householdId) || '';
  if (!householdId) {
    return res.status(400).json({ error: 'Missing householdId' });
  }

  try {
    const feedToken = (req.query && req.query.token) || '';
    if (feedToken) {
      const auth = await authenticate({
        headers: { authorization: `Bearer ${feedToken}` },
      });
      if (auth.error || auth.status) {
        return res.status(auth.status).json(auth.body);
      }
    }

    await ensureHouseholdTables();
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
    const plans = await sql`
      SELECT id, recipe_id, custom_title, date, slot_type
      FROM meal_plans
      WHERE household_id = ${householdId} AND deleted_at IS NULL
      ORDER BY date, slot_type;
    `;

    // Best-effort recipe titles (recipes table is created by /api/sync;
    // if it does not exist yet, fall back to custom titles / ids).
    const titles = {};
    try {
      const recipes = await sql`
        SELECT id, title FROM recipes WHERE household_id = ${householdId};
      `;
      for (const r of recipes) titles[r.id] = r.title;
    } catch (_) {
      // recipes table not created yet
    }

    const stamp = new Date()
      .toISOString()
      .replace(/[-:]/g, '')
      .replace(/\.\d{3}/, '');
    const lines = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Castiron//Meal Plan Feed//EN',
      'CALSCALE:GREGORIAN',
      `X-WR-CALNAME:Castiron (${householdId})`,
    ];
    for (const plan of plans) {
      const dateCompact = String(plan.date).replace(/-/g, '');
      const startTime = SLOT_TIMES[plan.slot_type] || SLOT_TIMES.dinner;
      const summary =
        plan.custom_title || titles[plan.recipe_id] || plan.recipe_id || 'Meal';
      lines.push(
        'BEGIN:VEVENT',
        `UID:${plan.id}@castironapp.vercel.app`,
        `DTSTAMP:${stamp}`,
        `DTSTART:${dateCompact}T${startTime}`,
        `DTEND:${dateCompact}T${addHour(startTime)}`,
        `SUMMARY:${escapeIcs(summary)}`,
        'END:VEVENT',
      );
    }
    lines.push('END:VCALENDAR');

    res.setHeader('Content-Type', 'text/calendar; charset=utf-8');
    res.setHeader(
      'Content-Disposition',
      `inline; filename="castiron-${householdId}.ics"`,
    );
    return res.status(200).send(lines.join('\r\n') + '\r\n');
  } catch (err) {
    console.error('Calendar feed error:', err);
    return res
      .status(500)
      .json({ error: 'Internal server error building calendar feed', details: String(err) });
  }
};
