# Plated — Todo

Living task tracker. Mirrors `design.md` and breaks the roadmap into granular
milestones and sub-milestones. Keep this file up to date after every commit.

## Status legend

- `[ ]` Not started
- `[~]` In progress
- `[x]` Done

---

## Milestone 0 — Repository baseline & workflow

### 0.1 Android-first template cleanup
- [x] Remove non-Android platform folders (iOS, web, macOS, linux, windows)
- [x] Configure Kotlin `MainActivity` under the correct package path
- [x] Target Android 14 (API 34)
- [x] Align `AGENTS.md`, `README.md`, `design.md`, `pubspec.yaml`

### 0.2 Working agreement
- [x] Ask before assuming; use the Question tool for clarifications
- [x] Commit and push frequently
- [x] Maintain this `Todo.md` with granular milestones/sub-milestones
- [x] Commit baseline and push to `origin/main`
- [ ] Update this file as work is completed

---

## Milestone 1 — Phase 1: Foundation & M3 Expressive UI

### 1.1 Dependencies & code generation
- [x] Add local persistence deps (`drift_flutter` 0.3.1, transitively `drift` 2.36.0 + `sqlite3_flutter_libs`)
- [x] Add state-management deps (`flutter_riverpod` 3.5.0, `riverpod_annotation` 4.0.8, `riverpod_generator` 4.0.10)
- [x] Add theming deps (`dynamic_color` 2.1.0, `google_fonts` 9.0.0)
- [x] Add utility deps (`uuid` 4.7.0, `path_provider` 2.1.6, `intl` 0.20.3)
- [x] Configure `build_runner` 2.17.1 / `drift_dev` 2.36.0 / `riverpod_generator` 4.0.10
- [x] Verify `flutter pub get` and a clean `flutter analyze` (targeted ignore for Flutter master's `material.dart` deprecation)

### 1.2 Drift SQLite schema (soft-delete + UUID + epoch ms)
- [x] `households` table
- [x] `recipes` table (JSON ingredients/instructions, rating, favorite, timestamps)
- [x] `cookbooks` table
- [x] `meal_plans` table (date, typed slot enum, servings)
- [x] `pantry_items` table (typed zone enum, expiration, barcode)
- [x] `grocery_items` table (aisle, checked, recipe link)
- [x] `sync_outbox` table (mutation queue, typed entity enum)
- [x] Database class (`AppDatabase` with injectable executor + `defaults()`)
- [x] DAOs + stream queries for every table, including soft-delete helpers
- [ ] Migration strategy from version 1 (deferred until schema changes after v1)

### 1.3 M3 Expressive theme layer
- [x] HTML color-palette reference file (`palette.html`, static M3 Expressive spec sheet)
- [ ] Culinary fallback palette tokens (Warm Tomato / Sage Herb / Saffron Gold / Warm Cream / Cast-Iron Charcoal / Parchment Border)
- [ ] `ColorScheme` derived from culinary seed with M3 roles
- [ ] Typography: Fraunces variable (display/headline) + Plus Jakarta Sans (body/label/numeric)
- [ ] Emphasized numeric tokens (48sp timer, 20sp ratio, 18sp step indicator)
- [ ] Shape tokens (24–28dp cards, 32dp sheet top corners, 56dp pill toolbar)
- [ ] Spring motion helper (mass 1.0, stiffness 180, damping 22)
- [ ] Haptic orchestration helper (medium/heavy/light impacts)
- [ ] Dynamic color via `dynamic_color` with graceful fallback
- [ ] Light/dark theme variants wired into `MaterialApp`

### 1.4 App shell & navigation
- [ ] 4-destination adaptive navigation (Recipes, Meal Plan, Grocery, Pantry)
- [ ] Navigation Rail for foldables/tablets
- [ ] Floating Kitchen Toolbar scaffolding (TTS, scale, timer tray, wake lock)

### 1.5 Recipe Box
- [x] Recipe Box main-screen HTML mockup (`mainscreen.html`, static, no logo asset)
- [ ] Recipe list with hero cards
- [ ] Cookbook organization
- [ ] Hierarchical categories + freeform tags
- [ ] Multi-rule advanced search (ingredients, time, rating, cookbook, pantry stock)
- [ ] Local recipe detail rendering
- [ ] Dynamic recipe scaling (fractions, serving counts, unit conversion)

### 1.6 Fuzzy duplicate resolution
- [ ] Title normalization + Levenshtein distance
- [ ] Canonical ingredient set + Jaccard similarity
- [ ] 80% threshold flagging
- [ ] Non-destructive merge review UI

### 1.7 Web clipper (Schema.org / JSON-LD)
- [ ] Headless WebView extraction script
- [ ] `Schema.org/Recipe` + JSON-LD parser
- [ ] Clean DOM fallback for broken microdata
- [ ] Route malformed markup to LLM fallback parser

### 1.8 Paprika native import (`.paprikarecipes` / `.paprikarecipe`)
- [x] Research format: bulk file is a ZIP of gzip-compressed JSON, one per recipe
- [ ] Obtain a sample export from the user to validate edge cases
- [ ] Parse bulk `.paprikarecipes` (ZIP) and single `.paprikarecipe` (gzip) files
- [ ] Map flat JSON keys: `name`, `description`, `ingredients`, `directions`, `notes`, `categories`
- [ ] Parse human timing strings (`prep_time`, `cook_time`, `total_time`) into minutes
- [ ] Parse `servings` and `scale` factor; split newline-delimited ingredients/instructions
- [ ] Map `rating`, `difficulty`, `on_favorites` → rating and `is_favorite`
- [ ] Preserve `source`, `source_url` and `created` timestamps
- [ ] Decode `photo_data` base64 JPEG primary photo and `photos[]` additional images
- [ ] Preserve Paprika `uid`/`hash` for stable re-import deduplication
- [ ] Import categories into cookbooks/categories without duplicates
- [ ] Retain `nutritional_info` as free text pending nutrition work (M5.2)
- [ ] Import progress UI with per-file error reporting and success/skip counts
- [ ] Idempotent re-import (no duplicate copies)
- [ ] Add parser tests against a sample export fixture

---

## Milestone 2 — Phase 2: Hands-Free Cook Mode

### 2.1 Step view
- [ ] Full-screen M3 Expressive step cards
- [ ] High-contrast 18sp step typography
- [ ] Step-scoped ingredient strikethrough
- [ ] Forward/back gesture mechanics

### 2.2 Inline timers
- [ ] Regex duration extraction from instruction text ("12 minutes", "1 hour")
- [ ] Matched tokens become interactive links
- [ ] Android Exact Alarm integration (`AlarmManager`)
- [ ] Foreground service for guaranteed delivery
- [ ] Named timers (recipe name + step context)

### 2.3 Voice & display controls
- [ ] Wakelock binding (`wakelock_plus`) during active cooking
- [ ] TTS step narration
- [ ] Continuous STT listener
- [ ] Voice macros: "Next step" / "Previous step"
- [ ] Voice macro: "Read ingredients"
- [ ] Voice macro: "Set timer for X minutes"

---

## Milestone 3 — Phase 3: Family Sync & Multi-Tenant Backend

### 3.1 Edge infrastructure
- [ ] Vercel serverless project (TypeScript)
- [ ] Provision Upstash Redis
- [ ] JWT auth guard (Supabase or Firebase Auth)
- [ ] Upstash Ratelimit guard (100 req/min, IP + user identity)

### 3.2 Household model
- [ ] Redis key layout (`household:{id}:meta`, `:members`, `:recipes`, `:grocery`, `:pantry`, `:meal_plans`)
- [ ] 6-char invite code generation + hash + 48h TTL
- [ ] Android App Link (`https://plated.app/join?code=XXXXXX`)
- [ ] Invite redemption + `SISMEMBER` authorization
- [ ] Full sync on join (`lastSyncAt: 0`)

### 3.3 Delta sync protocol
- [ ] `POST /api/sync` request schema
- [ ] Monotonic server timestamp allocation
- [ ] Last-Write-Wins conflict resolution
- [ ] Delta response generation (filter `updatedAt > lastSyncAt`)
- [ ] Client outbox drain + transactional settlement
- [ ] Purge acknowledged mutations + persist `serverTime` as `lastSyncAt`

---

## Milestone 4 — Phase 4: Pantry, Grocery & Meal Planner

### 4.1 Ingredient parsing
- [ ] Natural-language tokenizer (quantity, unit, name, aisle)
- [ ] Unit normalization (g, oz, ml, tbsp, cups)
- [ ] Supermarket aisle mapping (Produce, Dairy, Baking, Meat, Canned Goods, Other)

### 4.2 Smart grocery list
- [ ] Mathematical deduplication across recipes
- [ ] Live multi-shopper sync (strike-through, reorder, append)
- [ ] Grocery list UI grouped by aisle

### 4.3 Pantry
- [ ] Multi-zone inventory (Fridge, Freezer, Cupboard, Spice Rack)
- [ ] Expiration tracking + freshness rings (green >4d, amber 1–3d, red expired)
- [ ] ML Kit barcode scanning (EAN-8, EAN-13, UPC-A)
- [ ] Open Food Facts lookup (title, brand, weight, taxonomy)

### 4.4 Meal planner
- [ ] Weekly/monthly drag-and-drop calendar grid
- [ ] Four slots (Breakfast, Lunch, Dinner, Snacks)
- [ ] Pantry-aware one-tap grocery compilation
- [ ] `.ics` feed endpoint (`/api/calendar/:householdId.ics`)

---

## Milestone 5 — Phase 5: AI Importers, Nutrition & Launch Scaling

### 5.1 Share & AI ingestion
- [ ] Android Share Target intent filters (`text/plain`, `text/html`, `image/*`)
- [ ] Background ingestion task with status updates
- [ ] Gemini Flash structured-JSON extraction endpoint
- [ ] Strict recipe schema validation
- [ ] On-device OCR via ML Kit Text Recognition
- [ ] OCR text routed to local parser / Gemini fallback

### 5.2 Nutrition
- [ ] USDA FoodData Central Foundation API integration
- [ ] Per-serving decomposition (calories, protein, carbs, fiber, fats, sodium)
- [ ] M3 Expressive nutrition card with 2,000 kcal reference targets

### 5.3 Launch readiness
- [ ] Rate limiting across all edge endpoints
- [ ] Vercel Hobby → Pro transition
- [ ] Google Play Store production release checks
- [ ] `dart format`, `flutter analyze`, `flutter test` all passing

---

## Change log

- **Baseline:** Android-first template cleanup committed and pushed.
- **1.3:** Added `palette.html` — static M3 Expressive color/typography/shape/motion spec sheet.
- **1.5:** Added `mainscreen.html` — static Recipe Box mockup (no logo asset; user will supply branding).
- **1.1:** Added all planned dependencies, locked resolution, and verified `dart format`, `flutter analyze`, and `build_runner` all pass.
- **1.2:** Added `lib/data/` (tables, DAOs, `AppDatabase`), Drift codegen output, direct `drift` dependency; analyze and tests pass.
