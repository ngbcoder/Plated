# **Castiron — Product & Technical Design Document**

Offline-First Architectural Blueprint and Google Material 3 Expressive System Specification

# **1\. Executive Summary & Vision**

Castiron is an Android-first kitchen utility consolidating recipe management, intelligent meal planning, multi-location pantry tracking, and synchronized family grocery lists. Architecturally inspired by the offline resilience of Paprika Recipe Manager 4, Castiron addresses the degradation of modern culinary software caused by predatory subscriptions, intrusive display advertisements, aggressive user tracking, and network fragility during kitchen preparation.

The product operates under an offline-first architectural model. High-frequency interactions—such as checking off ingredients with coated hands, viewing active cooking stages, and modifying shopping lists inside cellular-shielded grocery stores—execute instantaneously against an embedded SQLite database managed by Drift. Network synchronization operates asynchronously via an edge-deployed, multi-tenant Vercel serverless layer backed by Upstash Redis. This topology achieves two operational objectives: it supports fully functional zero-cost private family deployments via free-tier cloud primitives while providing atomic isolation, strict rate-limiting, and state partition boundaries capable of scaling to hundreds of thousands of concurrent households.

Castiron implements Google Material 3 Expressive (M3 Expressive). Moving past sterile utilitarian interfaces, the software leverages non-linear physics-based spring animations, bold variable typographic scales, adaptive shape morphing, and wallpaper-derived dynamic theming. Kitchen environments present distinct physical constraints: screen viewing distances exceeding three feet, residual moisture on fingertips, variable counter lighting, and rapid task switching. Castiron solves these ergonomic challenges through high-contrast visual hierarchies, contextual dynamic controls, and hands-free interaction patterns.

# **2\. Target Platform & Tech Stack**

Castiron targets modern Android devices using Flutter, ensuring native hardware access, deterministic compilation, and reactive state presentation.

| Architecture Layer | Core Technology | Primary Functional Responsibility |
| :---- | :---- | :---- |
| Client Engine | Flutter 3.x (Dart 3.x) targeting Android 14+ (API Level 34\) | Cross-platform framework targeting native Android runtime, hardware canvas rendering, and high-frequency UI updates. |
| Client Platform Integrations | Android Share Sheet, ML Kit, Exact Alarms, TTS, STT | Direct ingestion of external media intents, on-device OCR, background timer scheduling, and hands-free kitchen voice interactions. |
| Client Local Storage | Drift (SQLite abstraction) | Offline relational persistence, reactive reactive streams, UUID v4 generation, and soft-delete tombstone tracking. |
| Client State Management | Riverpod (Code Generation) | Immutable reactive dependency injection, declarative business logic lifecycle, and outbox synchronization pipelining. |
| Edge API Routing | Vercel Serverless Functions (Node.js/TypeScript) | Stateless multi-tenant HTTP endpoints running delta sync routines, member verification, and calendar feed generation. |
| Remote State & Sync Cache | Upstash Redis (Serverless REST/RESP3 Engine) | Distributed household-scoped hashes, authorization sets, monotonic server timestamp allocation, and state caching. |
| Edge Protection & Throttling | Upstash Ratelimit | Sliding-window request throttling evaluated by client IP and authenticated JWT identity at the edge boundary. |
| Identity & Access Control | JWT via Firebase Auth or Supabase Auth | Cryptographic signature validation on every remote mutation, isolating household data across distributed tenants. |
| Machine Intelligence APIs | Gemini Flash, Open Food Facts, USDA FoodData Central | Structured JSON extraction from social/text payloads, global product barcode resolution, and macronutrient decomposition. |

## **Client-Side System Integration Points**

* **Android Native Share Target:** Registers explicit intent filters for `text/plain`, `text/html`, and `image/*`, routing unstructured TikTok captions, Instagram Reels, YouTube URLs, and raw clipboard text into the ingestion pipeline.  
* **Google ML Kit Text Recognition:** Processes on-device camera frames to extract text buffers from physical cookbooks, print clippings, and index cards without cloud latency.  
* **Android Exact Alarm API (`AlarmManager`):** Schedules hardware-level precise kitchen alarms running within Android foreground services, bypassing aggressive battery optimization (`Doze Mode`) to guarantee timely alerts.  
* **Material You Dynamic Color (`dynamic_color`):** Interrogates Android `Monet` system palettes, dynamically deriving accessible surface, tonal, and accent vectors mapped to expressive kitchen states.

# **3\. Google Material 3 Expressive (M3 Expressive) Design System**

## **Design Philosophy**

Castiron adopts the Material 3 Expressive specification, which balances utilitarian clarity with expressive, humanized aesthetics. Kitchen ergonomics dictate high glanceability at distances of 36–48 inches, immediate spatial affordance for non-sterile touch input, and motion cues indicating state updates without audio dependency.

## **Color System & Dynamic Theming**

Castiron extracts native Android 12+ system wallpaper palettes through dynamic theming pipelines. When system theming is disabled or running on legacy targets, the UI switches to an intentional culinary seed palette designed for warm legibility.

| Palette Role | Token Name | Hex Code | Semantic UI Context & Ergonomic Mapping |
| :---- | :---- | :---- | :---- |
| Primary Accent | Warm Tomato | `#C84B31` | High-priority primary CTAs ("Start Cook Mode", "Add Missing Items to Grocery"). |
| Secondary Accent | Sage Herb | `#4E6E58` | Confirmation states, verified pantry quantities, and checked shopping targets. |
| Tertiary Accent | Saffron Gold | `#D99B26` | Active timer badges, critical cook warnings, and nutritional macro callouts. |
| Light Surface | Warm Cream | `#FAF7F2` | Base background in Light Mode; minimizes blue-light strain in daytime kitchen settings. |
| Dark Surface | Cast-Iron Charcoal | `#18181A` | OLED-optimized low-glare dark base; eliminates high-contrast flare under dim lighting. |
| Neutral Outline | Parchment Border | `#E5E2DC` | Soft structural separators maintaining container boundaries without cluttering lists. |

## **Typography & Hierarchy**

The typographical architecture uses a dual-font structure combining editorial culinary warmth with technical UI clarity:

* **Display & Headline Styling (Fraunces Variable):** An expressive optical-size serif loaded at weights 600 through 800\. Applied strictly to recipe titles, hero banners, and active modal headers to anchor scan focus.  
* **Body, Label & Numeric Styling (Plus Jakarta Sans):** A geometric, high-x-height sans-serif configured for maximum horizontal legibility across micro-copy, ingredient listings, and structural settings.  
* **Emphasized Typographic Tokens:** Over-indexed font sizing applied directly to runtime kitchen metrics: 48sp tabular numerals for floating timer countdowns, 20sp bold tabular numerals for recipe scaling ratios, and 18sp semi-bold numerals for Cook Mode step indicators.

## **Shape & Container Morphing**

* **Corner Radii:** Primary cards (recipe hero items, active step boxes) use generous container radii of 24dp to 28dp. Dialog sheets, bottom sheets, and action drawers leverage asymmetric 32dp top-edge curves.  
* **Expressive Container Transforms:** Floating elements morph dynamically between states. A pill-shaped floating action bar (`height: 56dp`, `radius: 28dp`) expands via shared-axis shape morphs into an expanded timer dashboard or checklist panel upon interaction, preserving visual continuity.

## **Spring Motion & Tactile Feedback**

Castiron eliminates mechanical linear transitions in favor of physics-based spring models:

* **Spring Curves:** Configured via mass-spring-damper equations (\$Mass \= 1.0\$, \$Stiffness \= 180.0\$, \$Damping \= 22.0\$) applied to touch dismissals, list item reordering, and Cook Mode step transitions.  
* **Tactile Haptic Orchestration:** Complemented by localized Android haptic effects (`HapticFeedbackType.mediumImpact` on checkbox toggles; `HapticFeedbackType.heavyImpact` on countdown completions; subtle tick responses on drag-and-drop meal grid reordering).

## **Key M3 Expressive Components**

* **Floating Kitchen Toolbar:** An anchored bottom surface presenting non-intrusive runtime controls (TTS Toggle, Scale Multiplier, Timer Tray, WakeLock Lockout) with high thumb reachability.  
* **Segmented & Split Buttons:** Used for multi-intent actions, such as an "Add to Grocery" primary action grouped with a split chevron exposing "Add Missing Only" or "Add Custom Quantities".  
* **Hero Carousel:** A multi-browse horizontal card view presenting daily scheduled meals with asymmetric card peering to encourage fluid horizontal discovery.  
* **Wavy Progress Indicators:** Distinctive sinusoidal and linear M3 expressive progress bars conveying active timer status, shelf-life freshness stages, and nutritional macro distributions.  
* **Navigation Architecture:** A 4-destination adaptive bottom Navigation Bar on handhelds (Recipes, Meal Plan, Grocery, Pantry), morphing into an ergonomic Navigation Rail on foldable screens and tablet displays.

# **4\. Core Functional Features (Paprika 4 Feature Parity)**

## **Recipe Box & Organization**

Castiron provides fully local, zero-latency recipe cataloging:

* **Categorization Architecture:** Unlimited local storage of recipes partitioned across customizable Cookbooks, hierarchical Categories (e.g., *Weeknight* \> *Quick Prep*), and orthogonal freeform tags (e.g., *Low-FODMAP*, *Induction-Friendly*).  
* **Multi-Rule Advanced Search:** Drift-powered queries supporting intersectional filtering: search by multiple target ingredients (e.g., `garlic AND lime`), maximum total preparation time, minimum user rating, cookbook affiliation, or matching currently available pantry stock.  
* **Fuzzy Duplicate Resolution:** Background duplicate detection using Levenshtein distance matching on normalized recipe titles paired with Jaccard similarity indexing on canonical ingredient sets. Matches exceeding an 80% threshold flag a non-destructive merge review interface.  
* **Dynamic Recipe Scaling:** Dynamic scaling engine supporting fractions (0.5x, 1x, 2x, 3x) and arbitrary custom serving numbers. Integrates unit conversion algorithms (Imperial to Metric, volumetric to weight where density is known) with automated ingredient fraction rendering (e.g., converting 1.75 cups to \$1\\frac{3}{4}\$ cups).

## **Multi-Source Recipe Importer**

* **In-App Web Clipper:** Integrated headless WebView injecting an extraction script designed to parse `Schema.org/Recipe` and `JSON-LD` microdata blocks. If microdata is missing or broken, the engine extracts the clean inner DOM structure and passes the markup to an LLM fallback parser.  
* **Android Share Sheet Ingestion:** Native share target capturing intent links directly from TikTok, Instagram, YouTube, and mobile browsers, initiating an asynchronous background ingestion task with status updates.  
* **Social & Clipboard AI Parsing Pipeline:** Captions, video transcripts, raw text selections, and unstructured clipboard blobs are dispatched to a serverless edge endpoint running Gemini Flash. The model evaluates the unstructured content against a strict JSON schema:

```
{
  "name": "string",
  "prepTimeMinutes": "number",
  "cookTimeMinutes": "number",
  "servings": "number",
  "ingredients": [
    { "raw": "string", "quantity": "number", "unit": "string", "name": "string", "notes": "string" }
  ],
  "instructions": [
    { "stepNumber": "number", "text": "string", "detectedTimerSeconds": "number" }
  ]
}
```

* **On-Device OCR Scanner:** Camera capture pipeline using Google ML Kit Text Recognition. Optical text blocks are normalized, line-wrapped, and routed into the local parser or Gemini extraction endpoint to digitize print books, personal recipe cards, and physical clippings.

## **Hands-Free Cook Mode**

* **Ergonomic Display Controls:** Automatic continuous screen wakelock (`wakelock_plus`) preventing display timeout during active cooking sessions.  
* **Card-Based Step Presentation:** Full-screen M3 Expressive step cards with high-contrast 18sp typography, interactive strikethrough ingredients relevant exclusively to the active step, and intuitive forward/back gesture mechanics.  
* **Inline Dynamic Timers:** Regular expression sweeps run across step instructional text, identifying time strings (e.g., "simmer for 12 minutes", "bake for 1 hour"). Matched tokens transform into interactive links. Tapping instantly spawns an Android Exact Alarm foreground timer titled with the active recipe name and step context.  
* **Voice-Driven Accessibility:** Text-to-Speech (TTS) narrating instructional steps, synchronized with continuous on-device Speech-to-Text (STT) voice recognition listening for operational macro keywords:  
  * *"Next step"* / *"Previous step"* (Navigates the step sequence)  
  * *"Read ingredients"* (Synthesizes step-scoped components)  
  * *"Set timer for \[X\] minutes"* (Spawns a named background timer)

## **Meal Planner & Calendar Sync**

* **Calendar Management Grid:** Interactive drag-and-drop planning surface spanning weekly and monthly granular views, segmented across four distinct meal slots: Breakfast, Lunch, Dinner, and Snacks.  
* **Pantry-Aware Grocery Generation:** Single-tap batch compilation translating the active week's scheduled meals into a consolidated shopping list. The compilation pipeline checks the local pantry database, omitting in-stock pantry items from the generated grocery list.  
* **External Calendar Integration:** Stateless Vercel serverless endpoint producing dynamic `.ics` iCalendar feeds (`/api/calendar/:householdId.ics`). Allows users to subscribe to their household meal plan directly from Google Calendar, Apple Calendar, or Outlook.

## **Shared Pantry & Barcode Scanner**

* **Multi-Zone Inventory Storage:** Spatial partition of household goods categorized across four standard temperature zones: Fridge, Freezer, Cupboard, and Spice Rack.  
* **Freshness & Expiration Tracking:** Date tracking visualizing deterioration metrics via M3 Expressive colored freshness rings: green (\>4 days remaining), amber (1–3 days), and red (expired).  
* **ML Kit Barcode Resolver:** Real-time on-device barcode scanning (`Google ML Kit Barcode Scanning`). Decoded EAN-8, EAN-13, and UPC-A barcodes query the Open Food Facts REST API, automatically extracting product titles, brands, net package weights, and pantry taxonomy mappings.

## **Smart Grocery List**

* **Ingredient Natural Language Parsing:** RegEx and algorithmic tokenization separating complex human entries into discrete data fields: numeric quantities, standardized units of measure (e.g., grams, ounces, milliliters, tablespoons), canonical food names, and mapped supermarket aisles (Produce, Dairy, Baking, Meat, Canned Goods).  
* **Intelligent Item Deduplication:** Automatic mathematical consolidation of identical items sourced from multiple recipes. Example: combining `1 cup whole milk` and `2 cups whole milk` into a single line item of `3 cups whole milk`.  
* **Real-Time Cross-Shopping Sync:** Rapid delta-sync ensures two household members shopping concurrently see items strike through, reorder, and append without collision or overwrite errors.

## **Nutritional Analysis**

* **Nutritional Decomposition:** Maps recipe ingredients against the USDA FoodData Central Foundation API to calculate energy and nutrient balances.  
* **Nutritional Visualization:** Renders an M3 Expressive nutrition card breaking down total calories, protein, carbohydrates, dietary fiber, fats, and sodium per single serving, complete with percentage targets based on standard 2,000 kcal reference diets.

# **5\. Multi-Tenant Data Architecture & Sync Engine**

Castiron ensures data ownership by keeping a local Drift SQLite database on the client device while synchronizing with an Upstash Redis datastore in the cloud.

```
+-----------------------------------------------------------------+
|                       CLIENT APPLICATION                        |
|                                                                 |
|   +-----------------------+           +---------------------+   |
|   | Drift SQLite Engine   |           | Reactive State      |   |
|   | (Local Relational DB) | <-------> | (Riverpod Model)    |   |
|   +-----------------------+           +---------------------+   |
|               |                                  ^              |
|               v                                  |              |
|   +---------------------------------------------------------+   |
|   | Delta Sync Worker (Outbox Queue & Sync Coordinates)     |   |
|   +---------------------------------------------------------+   |
+--------------------------------|--------------------------------+
                                 | HTTPS / JSON (Bearer JWT)
                                 v
+-----------------------------------------------------------------+
|                     EDGE SERVERLESS BACKEND                     |
|                                                                 |
|   +---------------------------------------------------------+   |
|   | Vercel Serverless Function: POST /api/sync              |   |
|   | - Upstash Rate Limit Guard                              |   |
|   | - JWT Household Authorization Check                     |   |
|   | - LWW Conflict Resolution Engine                        |   |
|   +---------------------------------------------------------+   |
|                                |                                |
|                                v                                |
|   +---------------------------------------------------------+   |
|   | Upstash Redis (Household-Scoped Key Hierarchy)          |   |
|   | - household:{id}:meta                                   |   |
|   | - household:{id}:members                                |   |
|   | - household:{id}:recipes                                |   |
|   | - household:{id}:grocery                                |   |
|   | - household:{id}:pantry                                 |   |
|   +---------------------------------------------------------+   |
+-----------------------------------------------------------------+
```

## **Local SQLite Schema (Drift Definition)**

The local SQLite instance implements UUID v4 string identifiers, epoch millisecond timestamps, and soft-delete tombstone flags across all sync-capable tables.

```
-- Core Household Entity
CREATE TABLE households (
    id TEXT PRIMARY KEY NOT NULL,
    name TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
);

-- Recipes Entity
CREATE TABLE recipes (
    id TEXT PRIMARY KEY NOT NULL,
    household_id TEXT NOT NULL,
    title TEXT NOT NULL,
    cookbook_id TEXT,
    servings INTEGER NOT NULL DEFAULT 4,
    prep_time_minutes INTEGER NOT NULL DEFAULT 0,
    cook_time_minutes INTEGER NOT NULL DEFAULT 0,
    ingredients_json TEXT NOT NULL, -- Array of serialized ingredient objects
    instructions_json TEXT NOT NULL, -- Array of serialized step objects
    notes TEXT,
    source_url TEXT,
    rating INTEGER DEFAULT 0,
    is_favorite INTEGER NOT NULL DEFAULT 0,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    FOREIGN KEY(household_id) REFERENCES households(id) ON DELETE CASCADE
);

-- Cookbooks Grouping Entity
CREATE TABLE cookbooks (
    id TEXT PRIMARY KEY NOT NULL,
    household_id TEXT NOT NULL,
    name TEXT NOT NULL,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    FOREIGN KEY(household_id) REFERENCES households(id) ON DELETE CASCADE
);

-- Meal Planning Slots
CREATE TABLE meal_plans (
    id TEXT PRIMARY KEY NOT NULL,
    household_id TEXT NOT NULL,
    recipe_id TEXT,
    custom_title TEXT,
    date TEXT NOT NULL, -- ISO-8601 YYYY-MM-DD
    slot_type TEXT NOT NULL, -- 'BREAKFAST', 'LUNCH', 'DINNER', 'SNACK'
    servings INTEGER NOT NULL DEFAULT 4,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    FOREIGN KEY(household_id) REFERENCES households(id) ON DELETE CASCADE,
    FOREIGN KEY(recipe_id) REFERENCES recipes(id) ON DELETE SET NULL
);

-- Multi-Zone Pantry Items
CREATE TABLE pantry_items (
    id TEXT PRIMARY KEY NOT NULL,
    household_id TEXT NOT NULL,
    name TEXT NOT NULL,
    quantity REAL NOT NULL DEFAULT 1.0,
    unit TEXT NOT NULL,
    storage_zone TEXT NOT NULL, -- 'FRIDGE', 'FREEZER', 'CUPBOARD', 'SPICE'
    expiration_date TEXT, -- ISO-8601 Date
    barcode TEXT,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    FOREIGN KEY(household_id) REFERENCES households(id) ON DELETE CASCADE
);

-- Grocery Items
CREATE TABLE grocery_items (
    id TEXT PRIMARY KEY NOT NULL,
    household_id TEXT NOT NULL,
    recipe_id TEXT,
    name TEXT NOT NULL,
    quantity REAL NOT NULL DEFAULT 1.0,
    unit TEXT NOT NULL,
    aisle TEXT NOT NULL DEFAULT 'Other',
    is_checked INTEGER NOT NULL DEFAULT 0,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    FOREIGN KEY(household_id) REFERENCES households(id) ON DELETE CASCADE,
    FOREIGN KEY(recipe_id) REFERENCES recipes(id) ON DELETE SET NULL
);

-- Local Synchronization Outbox
CREATE TABLE sync_outbox (
    mutation_id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL, -- 'RECIPE', 'GROCERY', 'PANTRY', 'MEAL_PLAN'
    entity_id TEXT NOT NULL,
    payload_json TEXT NOT NULL,
    created_at INTEGER NOT NULL
);
```

## **Upstash Redis Key Layout (Multi-Tenant Isolation)**

Data isolation is guaranteed across households by prefixing all Redis keys with the authenticated household identifier:

* `household:{householdId}:meta` (Hash: `name`, `ownerId`, `inviteCodeHash`, `createdAt`)  
* `household:{householdId}:members` (Set: containing authorized `userId` strings)  
* `household:{householdId}:recipes` (Hash: `recipeId` \-\> serialized JSON object)  
* `household:{householdId}:grocery` (Hash: `itemId` \-\> serialized JSON object)  
* `household:{householdId}:pantry` (Hash: `itemId` \-\> serialized JSON object)  
* `household:{householdId}:meal_plans` (Hash: `planId` \-\> serialized JSON object)  
* `invite:{inviteCode}` (String: `householdId` lookup with a 48-hour expiration TTL)

## **Delta Synchronization Protocol (`POST /api/sync`)**

Castiron syncs local Drift state changes with Upstash Redis through a delta sync routine.

### **Synchronization Request Sequence**

1. The client retrieves the current high-water mark timestamp (`lastSyncAt`) from local secure storage.  
2. The client pulls unacknowledged records from the `sync_outbox` table.  
3. The client issues a `POST` request to `/api/sync` containing the client payload:

```
{
  "householdId": "f7d3a2b1-4c5e-4a8f-9e12-3a5b8c9d0e1f",
  "lastSyncAt": 1711929600000,
  "mutations": [
    {
      "entityType": "GROCERY",
      "entityId": "a1b2c3d4-e5f6-7a8b-9c0d-1e2f3a4b5c6d",
      "updatedAt": 1711930200000,
      "deletedAt": null,
      "data": {
        "id": "a1b2c3d4-e5f6-7a8b-9c0d-1e2f3a4b5c6d",
        "householdId": "f7d3a2b1-4c5e-4a8f-9e12-3a5b8c9d0e1f",
        "name": "Oat Milk",
        "quantity": 2,
        "unit": "cartons",
        "aisle": "Dairy Alternative",
        "isChecked": true,
        "updatedAt": 1711930200000,
        "deletedAt": null
      }
    }
  ]
}
```

### **Edge Processing Execution Logic**

1. **Authentication & Rate Validation:** The server verifies the caller's JWT, extracting `userId`. The IP and `userId` are passed through Upstash Ratelimit (100 requests per minute ceiling).  
2. **Access Control:** Server evaluates `SISMEMBER household:{householdId}:members {userId}`. A `0` response triggers an immediate HTTP `403 Forbidden`.  
3. **Monotonic Server Timestamp:** The server captures `serverTime = Date.now()`.  
4. **Conflict Resolution via Last-Write-Wins (LWW):**  
   * For each incoming mutation, the server inspects the existing target hash key (`household:{householdId}:{entityType}`).  
   * If `incoming.updatedAt > existing.updatedAt` or the record is new, the server updates the Redis hash with the incoming object.  
   * If `incoming.updatedAt <= existing.updatedAt`, the incoming mutation is dropped in favor of the newer cloud state.  
5. **Delta Response Generation:**  
   * The server runs a Redis pipeline scanning all entity hashes for the target household.  
   * Filters all entities where `item.updatedAt > request.lastSyncAt`.  
   * Returns an HTTP `200 OK` response:

```
{
  "serverTime": 1711930350000,
  "deltas": {
    "recipes": [],
    "grocery": [
      {
        "id": "b9c8d7e6-f5a4-3b2c-1d0e-9f8a7b6c5d4e",
        "name": "Kosher Salt",
        "quantity": 1,
        "unit": "box",
        "aisle": "Baking",
        "isChecked": false,
        "updatedAt": 1711930280000,
        "deletedAt": null
      }
    ],
    "pantry": [],
    "mealPlans": []
  }
}
```

6. **Client Settlement:** Client writes incoming delta changes into local Drift tables within a single database transaction, purges acknowledged mutations from `sync_outbox`, and sets its local `lastSyncAt` value to `serverTime`.

## **Household Invite & Family Sharing Flow**

* **Invite Generation (`POST /api/household/invite`):** An authorized member requests an invite code. The server generates a cryptographically secure 6-character alphanumeric token, hashes it, and writes `invite:{token} -> householdId` with a 48-hour TTL. An Android App Link is returned (`https://castironapp.vercel.app/join?code=XXXXXX`).  
* **Invite Redemption (`POST /api/household/join`):** The joining member authenticates on their device and inputs the code or opens the App Link. The server resolves the token, appends the user's `userId` to `household:{householdId}:members`, and responds with the new `householdId`. The client initializes an immediate full synchronization pass (`lastSyncAt: 0`) to clone all household assets into local storage.

# **6\. Phased Implementation Roadmap & Public Launch Readiness**

```
+-----------------------------------------------------------------------------------+
|                           PHASED IMPLEMENTATION ROADMAP                           |
+-----------------------------------------------------------------------------------+
| Phase 1: Foundation & M3 Expressive UI                                            |
| [====================================]                                            |
| Drift SQLite Core, M3 Palette & Typographic System, Schema.org Extraction Engine  |
+-----------------------------------------------------------------------------------+
| Phase 2: Hands-Free Cook Mode                                                     |
|                                       [====================================]      |
| Step View, Exact Alarms, WakeLock, TTS Narration & Voice Command Listener         |
+-----------------------------------------------------------------------------------+
| Phase 3: Family Sync & Multi-Tenant Backend                                       |
|                                                                            [====] |
| Vercel API, Upstash Redis Hash Layout, JWT Guard, Delta Sync Engine               |
+-----------------------------------------------------------------------------------+
| Phase 4: Pantry, Grocery & Meal Planner                                           |
|                                                                                   |
| Ingredient Deduplication, ML Kit Barcode Scan, Drag-and-Drop Calendar, .ics Feed  |
+-----------------------------------------------------------------------------------+
| Phase 5: AI Importers, Nutrition & Launch Scaling                                 |
|                                                                                   |
| Share Intent Pipe, Gemini Flash Extraction, USDA Analysis, Upstash Pro Production |
+-----------------------------------------------------------------------------------+
```

## **Phase 1: Foundation & M3 Expressive UI**

* Configure the base Flutter project with support for Android 14+ (API Level 34).  
* Establish the complete Drift relational SQLite schema including soft-delete tracking.  
* Implement the Google Material 3 Expressive theme layer, integrating dynamic wallpaper extraction and custom culinary fallback palettes.  
* Build the primary Recipe Box view: cookbook organization, advanced search, and local detail rendering.  
* Implement the embedded web clipping engine targeting `Schema.org/Recipe` JSON-LD metadata.

## **Phase 2: Hands-Free Cook Mode**

* Implement the full-screen M3 Expressive step-by-step cooking interface with dynamic touch targets.  
* Build regular expression parsing to automatically extract inline duration strings from instruction steps.  
* Integrate with native Android Exact Alarms (`AlarmManager`) running within a persistent foreground service.  
* Integrate native Text-to-Speech (TTS) step readouts and asynchronous voice command listeners (`speech_to_text`) for hands-free navigation.  
* Bind the active screen wakelock (`wakelock_plus`) to ensure display stability throughout cooking workflows.

## **Phase 3: Family Sync & Multi-Tenant Backend**

* Deploy serverless edge infrastructure to Vercel with structured TypeScript API routing.  
* Provision an Upstash Redis datastore using the multi-tenant key schema outlined in Section 5\.  
* Enforce JWT authentication guards across all API endpoints (via Supabase or Firebase Auth).  
* Build the 6-character household invite code generation and Android App Link redemption flows.  
* Build the Drift outbox sync queue on the client and connect it to the server's Last-Write-Wins (LWW) delta synchronization protocol.

## **Phase 4: Pantry, Grocery & Meal Planner**

* Build the smart ingredient natural language parser and unit-combining deduplication engine.  
* Implement on-device camera barcode scanning via Google ML Kit, connected to the Open Food Facts lookup API.  
* Implement the shared grocery list UI with live multi-shopper synchronization updates.  
* Build the drag-and-drop weekly/monthly meal planning calendar, complete with one-tap grocery compilation.  
* Deploy the dynamic iCalendar (`.ics`) feed generation endpoint on Vercel for external calendar subscriptions.

## **Phase 5: AI Importers, Nutrition & Public Launch Scaling**

* Configure native Android Share Target intent filters to ingest URLs, text snippets, and images into the application.  
* Implement the Gemini Flash extraction pipeline to parse unstructured social captions, video transcripts, and raw OCR text into validated recipe schemas.  
* Connect the ingredient database to the USDA FoodData Central Foundation API to calculate dynamic nutrition profiles.  
* Implement Upstash Ratelimit sliding-window protections across edge endpoints to prevent abuse.  
* Finalize production infrastructure, transition serverless deployments from Vercel Hobby to Vercel Pro, and run Google Play Store production release checks.

