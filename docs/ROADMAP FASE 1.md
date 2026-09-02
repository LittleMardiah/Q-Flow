# ROADMAP PHASE 1 — Q-Flow v1.0

**Foundation & Database – Weeks 1-2**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Phase** | Phase 1 – Foundation & Database |
| **Document Version** | 1.0 (Initial Roadmap) |
| **Created Date** | 2026-08-13 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ READY FOR EXECUTION |
| **Duration** | Weeks 1-2 (10 business days) |
| **Features Covered** | F001, F002, F003, F013 |
| **Phase Alignment** | BLUEPRINT_ROADMAP.md (Master Guide) |
| **Document References** | PRD v1.6, DATABASE_SCHEMA v1.0, LOGIC_FLOW v1.0, TDD v1.0 |

---

## 📋 EXECUTIVE SUMMARY

### Phase Objective

Establish the **foundational layer** of Q-Flow by creating a robust SQLite database schema, implementing the FSRS 4.5 algorithm with confidence weighting, and validating performance across device tiers (T1/T2/T3). This phase ensures all downstream features (Phases 2-5) have a solid, tested infrastructure.

### Why This Phase Matters

- **Database is the spine** – All features depend on correct schema, PRAGMA configuration, and query optimization
- **FSRS is the core algorithm** – Must be mathematically correct (15 unit tests) before review workflow is built
- **Device tier optimization** – T3 devices (MediaTek Helio G80) have tight constraints; PRAGMA tuning now prevents performance issues later
- **Risk mitigation** – Schema migration bugs caught now, not Week 6

### Features Included

| Feature ID | Feature Name | Priority | Weeks |
|------------|-------------|----------|--------|
| **F001** | FSRS 4.5 Engine (Dart Isolate) | P0 | 1-2 |
| **F002** | Deck & Card CRUD | P0 | 1-2 |
| **F003** | SQLite + PRAGMA (T1/T2/T3) | P0 | 1 |
| **F013** | Offline Sync Metadata (V1.1-ready schema) | P2 | 1 |

### Success Criteria (Measurable)

- ✅ All 11 SQLite tables created with correct schema from DATABASE_SCHEMA v1.0
- ✅ PRAGMA per device tier applied and validated (T1/T2/T3)
- ✅ FSRS 4.5 formula implemented in Dart; 15/15 unit test scenarios pass
- ✅ Device tier auto-detection working (stored in users.device_tier)
- ✅ Startup time ≤3 seconds (including DB initialization)
- ✅ Query performance p95 ≤40ms on T3 (due cards query)
- ✅ Foreign keys enforced; soft-delete columns present
- ✅ Test data fixtures loaded (sample decks, cards, qaris)

### Estimated Timeline

- **Week 1:** Database schema + PRAGMA + device tier detection (Days 1-5)
- **Week 2:** FSRS algorithm + unit tests + fixtures + integration (Days 6-10)
- **Gate:** Phase 1 sign-off checklist at end of Week 2

### Dependency Status

- **Prerequisites:** None (Phase 1 is first)
- **Unlocks:** Phase 2 (NLP & Review Logic), Phase 3 (Audio Engine)
- **Critical path:** FSRS formula must be correct before review workflow

---

## 🎯 WEEK-BY-WEEK BREAKDOWN

### WEEK 1: DATABASE SCHEMA & DEVICE TIER DETECTION (Days 1-5)

#### Day 1-2: Schema Initialization & Core Tables

**Daily Goal:** Create database file, define all 11 tables with indexes and constraints.

**Tasks:**

1. **Database Initialization** (database_init.dart)
   - Create SQLite database file at `/data/data/com.qflow.app/databases/qflow.db`
   - Execute `V001_initial_schema.sql` (all 11 tables)
   - Verify schema integrity with `PRAGMA integrity_check`

2. **Core Tables (Day 1)**
   - ✓ `users` – Single default user (id = 'default-user', name = 'Pengguna Q-Flow')
   - ✓ `decks` – Deck metadata (name, category, color, stats)
   - ✓ `cards` – Card content (front_text, back_text, FSRS columns)
   - ✓ `reviews` – Review history (user input, FSRS updates, timestamp)

3. **Audio & Metadata Tables (Day 2)**
   - ✓ `audio_files` – Audio storage metadata (qari_audio_url, user_recording_path, sync_drift_ms)
   - ✓ `waveforms` – Waveform data (audio_file_id, samples, peaks)
   - ✓ `qaris` – Qari reference (name, rating, language, audio_url)

4. **System Tables (Day 2)**
   - ✓ `settings` – User preferences (FSRS retention, recording bitrate, theme)
   - ✓ `statistics` – Daily aggregated stats (retention_rate, study_minutes, streak)
   - ✓ `sync_queue` – V1.1 cloud sync (entity_type, operation, payload, status)
   - ✓ `schema_migrations` – Version tracking (version, name, applied_at)

**Deliverables:**
- [ ] `V001_initial_schema.sql` (3KB, all DDL)
- [ ] `lib/data/datasources/local/database_init.dart` (schema execution, verification)
- [ ] Database file created at app startup

**Success Metrics (Day 2 EOD):**
- `SELECT COUNT(*) FROM sqlite_master WHERE type='table'` returns 11
- `PRAGMA foreign_keys=ON; PRAGMA integrity_check;` both pass
- Startup time for DB init ≤1.5s

---

#### Day 3-4: PRAGMA Configuration & Index Optimization

**Daily Goal:** Apply device-tier PRAGMA settings, create all indexes for query performance.

**Tasks:**

1. **PRAGMA Configuration (database_client.dart)**
   
   **Universal (All Tiers):**
   ```
   PRAGMA journal_mode = WAL;
   PRAGMA synchronous = NORMAL;
   PRAGMA cache_size = -32000;            // 32MB cache
   PRAGMA foreign_keys = ON;
   PRAGMA temp_store = MEMORY;
   PRAGMA locking_mode = NORMAL;
   PRAGMA busy_timeout = 5000;            // 5s lock timeout
   ```

   **Device-Tier Specific:**
   - **T1 (Flagship):** `wal_autocheckpoint = 1000`, `mmap_size = 268435456` (256MB)
   - **T2 (Mid-range):** `wal_autocheckpoint = 500`, `mmap_size = 134217728` (128MB)
   - **T3 (Budget):** `wal_autocheckpoint = 100`, `mmap_size = 0` (reduced), `PRAGMA optimize`

2. **Index Creation (V001_initial_schema.sql)**
   - ✓ `idx_cards_next_review` ON cards(next_review_at_unix) – Critical for due card queries
   - ✓ `idx_cards_frozen_until` ON cards(frozen_until_unix) – For amortisation filter
   - ✓ `idx_cards_deck_id` ON cards(deck_id) – Deck queries
   - ✓ `idx_reviews_card_id` ON reviews(card_id) – Review history lookup
   - ✓ `idx_reviews_user_id` ON reviews(user_id) – User stats aggregation
   - ✓ `idx_decks_user_id` ON decks(user_id) – User's decks
   - ✓ `idx_statistics_user_id` ON statistics(user_id, stats_date DESC) – Stats time-series
   - ✓ `idx_sync_queue_status` ON sync_queue(id_sync_status) – Sync filtering (V1.1)
   - ✓ `idx_users_updated_at` ON users(updated_at_unix DESC) – Sync timestamp tracking

3. **Query Validation (database_client_test.dart)**
   - Test: Query due cards for deck → Expected <40ms on T3
   - Test: Statistics aggregation query → Expected <50ms on T1
   - Test: Sync queue filter → Expected <5ms all tiers

**Deliverables:**
- [ ] PRAGMA applied per device tier in database_client.dart
- [ ] All 9 indexes created and verified
- [ ] Performance benchmarks logged (p50, p95, p99 latencies)

**Success Metrics (Day 4 EOD):**
- `PRAGMA query_plan_stats ON;` shows index usage for all queries
- Due cards query: T1 <5ms, T2 <15ms, T3 <40ms (p95)
- No "SCAN TABLE" warnings in slow query logs

---

#### Day 5: Device Tier Detection & Default User Creation

**Daily Goal:** Auto-detect device tier, create default user, load initial settings.

**Tasks:**

1. **Device Tier Detection (device_info_service.dart)**
   
   **Detection Logic:**
   - Query Android/iOS device properties (RAM, CPU, storage type)
   - **T1 Flagship:** Snapdragon 870+ or Apple A14+ (≥8GB RAM)
   - **T2 Mid-range:** Snapdragon 680-750 or Apple A11-A12 (3-4GB RAM)
   - **T3 Budget:** MediaTek Helio G80, Snapdragon 430-600 (2-4GB RAM, eMMC storage)
   - Store result in `users.device_tier` column

2. **Default User Creation (database_init.dart)**
   
   ```sql
   INSERT INTO users (
     id, name, email, language_code, theme_mode,
     device_tier, device_model, os_version,
     created_at, updated_at, created_at_unix, updated_at_unix
   ) VALUES (
     'default-user',
     'Pengguna Q-Flow',
     'user@qflow.local',
     'id',
     'light',
     [T1|T2|T3],
     [device model from OS],
     [OS version],
     [ISO8601 now],
     [ISO8601 now],
     [unix timestamp],
     [unix timestamp]
   );
   ```

3. **Default Settings Initialization (settings_repository.dart)**
   
   ```sql
   INSERT INTO settings (
     user_id, fsrs_retention_threshold, recording_bitrate_kbps,
     autoplay_qari_audio, waveform_display_enabled
   ) VALUES (
     'default-user',
     0.9,            // 90% retention target
     64,             // AAC 64kbps
     1,              // Autoplay enabled
     1               // Waveform enabled
   );
   ```

4. **Initialization Verification (app_startup_test.dart)**
   - Assert: `users` table has exactly 1 row
   - Assert: `settings` table has exactly 1 row for default user
   - Assert: `device_tier` is T1, T2, or T3

**Deliverables:**
- [ ] `lib/services/device_info_service.dart` (tier detection)
- [ ] Default user + settings created on first app launch
- [ ] Tier stored in users.device_tier

**Success Metrics (Day 5 EOD):**
- First app launch: default user + settings auto-created
- Device tier correctly identified (verify manually on different devices)
- Startup flow: DB init + tier detection + user creation ≤2.5s total

---

### WEEK 2: FSRS ALGORITHM & FIXTURES (Days 6-10)

#### Day 6-7: FSRS 4.5 Formula Implementation (Dart Isolate)

**Daily Goal:** Implement complete FSRS 4.5 scheduling algorithm in Dart, prepare for Isolate wrapping.

**Tasks:**

1. **FSRS Formula Implementation (fsrs_calculator.dart)**
   
   **Confidence Multipliers (q score mapping):**
   ```dart
   final multipliers = {
     5: 2.0 - 0.5 * D - 0.2 * R,  // e.g., D=0.1, R=0.9 → 1.77×
     4: 1.56,                       // Interpolated
     3: 1.26,                       // e.g., D=0.5, R=0.9 → 1.26×
     2: 0.85,
     1: 0.6,
     0: 0.1
   };
   ```

   **Retention Decay Formula:**
   ```
   R = exp(ln(0.9) × elapsed_days / S_old)
   where ln(0.9) ≈ -0.10536
   ```

   **Difficulty Update:**
   ```
   H = -0.5 × (D_prev - 0.5) × (q - 3) / 3.0
   D_new = D_prev + H
   clamped to [0.0, 1.0]
   ```

   **Interval Calculation:**
   - If q ≥ 3 (correct): interval = S_new (updated stability)
   - If q == 2: interval = 7 days
   - If q == 1: interval = 3 days
   - If q == 0: interval = 1 day

2. **Isolate Wrapper (fsrs_isolate.dart)**
   
   **Purpose:** Non-blocking FSRS computation
   ```dart
   class FSRSIsolate {
     Future<FSRSUpdateResult> calculateSchedule(
       Card card,
       int userScore,
     ) async {
       return await compute(_fsrsCalculation, {
         'card': card,
         'userScore': userScore,
         'timestamp': DateTime.now().millisecondsSinceEpoch,
       });
     }
   }
   ```

3. **Edge Cases & Clamping**
   - S_new: clamped to [1.0, 36500.0] (max ~100 years)
   - D_new: clamped to [0.0, 1.0]
   - R_new: clamped to [0.0, 1.0]
   - elapsed_days: 0 if is_new == true

**Deliverables:**
- [ ] `lib/domain/usecases/fsrs_calculator.dart` (pure logic)
- [ ] `lib/data/repositories/fsrs_isolate.dart` (async wrapper)
- [ ] Documentation of formula + examples in code comments

**Success Metrics (Day 7 EOD):**
- All FSRS functions callable without errors
- Isolate successfully offloads computation
- Main thread remains responsive during FSRS calculation

---

#### Day 8: FSRS Unit Test Suite (15 Scenarios)

**Daily Goal:** Create comprehensive test suite covering all FSRS scenarios and edge cases.

**Test Cases (fsrs_calculator_test.dart):**

1. **New Card Tests (3 cases)**
   - q=5 (easy) → S_new=1.0, D_new≈0.83, next interval ≈1 day
   - q=3 (medium) → S_new=1.0, D_new=0.5, next interval ≈1 day
   - q=0 (hard) → S_new=1.0, D_new≈0.17, next interval ≈1 day

2. **Existing Card Tests (8 cases)**
   - High stability (S=20d), correct (q=5) → Slight increase
   - High stability (S=20d), incorrect (q=0) → Sharp decrease to ~1d
   - Medium difficulty (D=0.5), correct (q=3) → Balanced update
   - Low difficulty (D=0.2), wrong (q=1) → No harsh penalty
   - Difficulty increase (q=0) → D should decrease (easier misconception)
   - Difficulty decrease (q=5) → D should decrease slightly
   - Max stability (S=36500d) → Clamp correctly
   - Min interval edge case (elapsed_days=0) → Retention=1.0

3. **Retention Calculation Tests (4 cases)**
   - Retention formula: R = exp(ln(0.9) × elapsed_days / S)
   - Verify exponential decay matches expected curve
   - Verify clamping to [0.0, 1.0]
   - Verify retention at elapsed_days = 0 returns 1.0 (new card)
   - Verify retention at elapsed_days = Stability returns 0.9 (by definition)

**Expected Results (Examples):**
```
Test 1: New Card, q=5
Input: is_new=1, S_prev=0, D_prev=0.5, q=5
Output: S_new=1.0, D_new=0.833, R_new=0.9, interval=1 day
✅ PASS

Test 8: Existing Card, q=0 (incorrect)
Input: S_prev=10, D_prev=0.5, elapsed=5 days, q=0
Output: S_new=1.0 (0.1× multiplier), D_new=0.5, interval=1 day
✅ PASS

Test 15: High Stability Clamp
Input: S_prev=36500, multiplier=1.77
Calculation: S_new = 36500 × 1.77 = 64605 → clamped to 36500
✅ PASS
```

**Test Execution:**
```bash
flutter test test/domain/usecases/fsrs_calculator_test.dart -v
# Expected: 15/15 PASS
```

**Deliverables:**
- [ ] `test/domain/usecases/fsrs_calculator_test.dart` (15 unit tests)
- [ ] All 15/15 tests passing
- [ ] Test coverage report (expect >95% for FSRS module)

**Success Metrics (Day 8 EOD):**
- `flutter test` output: `15/15 tests passed`
- Code coverage: >95% for fsrs_calculator.dart

---

#### Day 9: Test Data Fixtures & Integration

**Daily Goal:** Load sample data (decks, cards, qaris) and verify integration with database.

**Tasks:**

1. **Test Fixtures (fixtures/test_data.dart)**
   
   **Sample Decks:**
   - Deck 1: "Quranic Verses (Mutasyabihat)" – 50 cards
   - Deck 2: "English Vocabulary" – 100 cards
   - Deck 3: "Islamic Science" – 75 cards

   **Sample Cards (per deck):**
   - Variety of FSRS states: is_new, in_learning (S=1-7 days), mature (S>30 days)
   - Difficulty spread: D=0.1 (easy), D=0.5 (medium), D=0.9 (hard)
   - Mix of harakat vs. non-harakat text

   **Qari Reference:**
   - 5 popular Qaris (e.g., Ar-Rahman, Al-Minshawi, etc.)
   - Audio metadata: URL, language, rating

2. **Fixture Loading (seed_database.dart)**
   
   ```dart
   Future<void> seedTestData() async {
     // 1. Clear existing data (optional for fresh start)
     // 2. Insert test decks
     // 3. Insert test cards
     // 4. Insert test qaris
     // 5. Log: "X decks, Y cards, Z qaris loaded"
   }
   ```

3. **Integration Verification (database_integration_test.dart)**
   - Query: "SELECT COUNT(*) FROM decks" → expect 3
   - Query: "SELECT COUNT(*) FROM cards" → expect 225
   - Query: "SELECT COUNT(*) FROM qaris" → expect 5
   - FSRS computation: Calculate next_review for a sample card → expect realistic interval

**Deliverables:**
- [ ] `test/fixtures/test_data.dart` (sample decks, cards, qaris)
- [ ] `lib/seeds/seed_database.dart` (fixture loader)
- [ ] Verified via integration tests

**Success Metrics (Day 9 EOD):**
- Test data loads without errors
- Queries against fixtures return expected row counts
- Sample FSRS calculation produces realistic results

---

#### Day 10: Performance Benchmarking & Phase 1 Validation

**Daily Goal:** Benchmark query performance on simulated T1/T2/T3 devices, finalize Phase 1 deliverables.

**Tasks:**

1. **Performance Profiling (benchmark_suite.dart)**
   
   **Queries to Benchmark:**
   - **Due Cards Query:** `SELECT * FROM cards WHERE next_review_at_unix ≤ ? AND frozen_until_unix IS NULL`
     - Target: <10ms (T1), <20ms (T2), <40ms p95 (T3)
   - **Statistics Aggregation:** SQL that computes retention_rate, study_minutes (Day/Week/Month)
     - Target: <50ms (T1), <100ms (T3)
   - **Search Cards:** `LIKE` query on front_text
     - Target: <100ms (T1)
   - **Sync Queue Filter:** `SELECT * FROM sync_queue WHERE id_sync_status = 'pending'`
     - Target: <5ms all tiers

2. **Device Tier Simulation (T3 Budget Device)**
   - Use Android Profiler to simulate slower storage (eMMC)
   - Measure actual query latencies
   - Identify any slow queries requiring optimization

3. **Phase 1 Sign-Off Checklist**
   - [ ] All 11 tables created with correct schema
   - [ ] PRAGMA per tier applied (T1/T2/T3)
   - [ ] Device tier auto-detection working
   - [ ] Default user + settings auto-created on first launch
   - [ ] FSRS 4.5 formula implemented (15/15 unit tests pass)
   - [ ] FSRS Isolate wrapper functional
   - [ ] Test fixtures loaded (3 decks, 225 cards, 5 qaris)
   - [ ] Query performance benchmarked (all targets met)
   - [ ] Startup time ≤3 seconds
   - [ ] No database corruption (PRAGMA integrity_check passes)

4. **Documentation & Code Review**
   - Comment all complex logic (FSRS formula, PRAGMA tuning)
   - Verify no TODO/FIXME comments left behind
   - Self-review all code changes

**Deliverables:**
- [ ] Performance benchmark report (latencies per query, per tier)
- [ ] Phase 1 sign-off checklist (100% items checked)
- [ ] Commit to git: `git commit -m "feat(phase1): Database schema, FSRS algorithm, fixtures complete"`

**Success Metrics (Day 10 EOD):**
- All benchmarks meet target latencies
- Phase 1 checklist 100% complete
- Startup time ≤3 seconds verified
- Code clean and ready for Phase 2

---

## 🎯 FEATURE DEEP DIVE

### Feature F001: FSRS 4.5 Engine (Dart Isolate)

**Description (from PRD v1.6):**
Implement the Free Spaced Repetition Scheduler v4.5 algorithm, a mathematically verified scheduling system that combines exponential decay + confidence weighting. The algorithm calculates the next review interval based on user's recall difficulty and correctness score.

**Why This Feature Matters:**
- **FSRS is the core** of the app; wrong formula = wrong scheduling = poor retention
- **Confidence weighting** (q=0→0.1×, q=5→1.77×) is superior to SM-2 (fixed 2.6× multiplier)
- **Isolate prevents freezing** – FSRS computation doesn't block UI on main thread

**Database Schema (from DATABASE_SCHEMA v1.0):**

| Column | Type | Purpose |
|--------|------|---------|
| `fsrs_stability_days` (S) | REAL | Days until retrieval drops to 90% |
| `fsrs_difficulty` (D) | REAL | Card difficulty [0.0-1.0] |
| `fsrs_retention_prob` (R) | REAL | Current retention probability |
| `next_review_at_unix` | INTEGER | Unix timestamp for next review |
| `last_review_at_unix` | INTEGER | Timestamp of last review |
| `is_new` | INTEGER | Flag: 1 = never reviewed |
| `frozen_until_unix` | INTEGER | Amortisation freeze timestamp |

**LOGIC_FLOW Reference (from LOGIC_FLOW v1.0, Section 3.1):**

```
STAGE 1: Fetch Target Retention (default 0.9)
STAGE 2: Calculate elapsed_days = (now - last_review) / 86400
STAGE 3: Update Stability using confidence multiplier
STAGE 4: Update Difficulty using performance score
STAGE 5: Calculate next_review interval
STAGE 6: Update Retention probability for tracking
```

**Implementation Checklist:**

- [ ] `fsrs_calculator.dart` – Pure Dart FSRS formula
  - [ ] `double calculateStability(double s, int q, double d, double r)` – Returns S_new
  - [ ] `double calculateDifficulty(double d, int q)` – Returns D_new
  - [ ] `double calculateRetention(double r, double elapsed, double s)` – Returns R_new
  - [ ] `int calculateInterval(int q, double s)` – Returns days until next review

- [ ] `fsrs_isolate.dart` – Async wrapper
  - [ ] `compute(_fsrsCalculation, Map data)` – Non-blocking call
  - [ ] Static function `_fsrsCalculation()` – For Isolate dispatch

- [ ] `fsrs_calculator_test.dart` – 15 unit tests (all scenarios)

- [ ] `card_repository_impl.dart` – Database integration
  - [ ] `updateCardAfterReview(Card card, FSRSUpdateResult result)` – Persist updates

**Validation Examples (from LOGIC_FLOW v1.0):**

```
Example 1: New Card, q=5 (easy)
Input: is_new=1, S_prev=0, D_prev=0.5, q=5, elapsed=0
Output: S_new=1.0, D_new=0.833, next_interval=1 day
Verify: D increases (1.0 - 0.5) × (5 - 3) / 3 ≈ 0.333 ✓

Example 2: Existing Card, q=0 (incorrect)
Input: S_prev=10, D_prev=0.5, q=0, elapsed=5
Output: S_new=1.0 (0.1× multiplier), next_interval=1 day
Verify: Aggressive retry (1 day) for misconception ✓

Example 3: Mature Card, q=5 (easy)
Input: S_prev=20, D_prev=0.3, q=5, elapsed=10
Multiplier: 2.0 - 0.5×0.3 - 0.2×0.95 = 1.67×
Output: S_new ≈ 33.4, D_new ≈ 0.2, next_interval ≈33 days
Verify: Long interval for mature, easy card ✓
```

**Integration Points:**

- **Input from:** Card entity (current FSRS state, last review timestamp)
- **Input from:** User review (score q ∈ {0,1,2,3,4,5})
- **Output to:** Card entity (updated S, D, R, next_review_at_unix)
- **Output to:** Reviews table (audit trail of FSRS updates)

**Performance Target:**
- Non-blocking computation via Isolate
- Main thread remains responsive (<16ms frame budget for 60 FPS)
- FSRS calculation completes in <200ms even on T3

---

### Feature F002: Deck & Card CRUD

**Description (from PRD v1.6):**
Implement Create-Read-Update-Delete operations for flashcard decks and individual cards. Decks organize cards into study units; cards contain the learning material (front/back text, audio references).

**Database Schema (from DATABASE_SCHEMA v1.0):**

**Decks Table:**

| Column | Type | Purpose |
|--------|------|---------|
| `id` | TEXT | UUIDv4 primary key |
| `user_id` | TEXT | Foreign key to users (default-user for V1.0) |
| `name` | TEXT | Deck name (e.g., "Quranic Verses") |
| `description` | TEXT | Optional deck description |
| `category` | TEXT | Category (quran, vocabulary, science, etc.) |
| `total_cards` | INTEGER | Denormalized count for performance |
| `due_cards` | INTEGER | Cards due for review (cached) |
| `daily_limit_cards` | INTEGER | User-set daily study quota |
| `is_deleted` | INTEGER | Soft-delete flag |

**Cards Table:**

| Column | Type | Purpose |
|--------|------|---------|
| `id` | TEXT | UUIDv4 primary key |
| `deck_id` | TEXT | Foreign key to decks |
| `front_text` | TEXT | Question/prompt (supports harakat + cloze markers) |
| `back_text` | TEXT | Answer/content |
| `qari_id` | TEXT | Foreign key to qaris (optional, for Quran cards) |
| `fsrs_stability_days` (S) | REAL | Days until 90% retention |
| `fsrs_difficulty` (D) | REAL | Card difficulty [0.0-1.0] |
| `fsrs_retention_prob` (R) | REAL | Current retention probability |
| `next_review_at_unix` | INTEGER | Unix timestamp for next review |
| `is_new` | INTEGER | 1 = never reviewed |
| `frozen_until_unix` | INTEGER | Amortisation freeze timestamp |
| `is_deleted` | INTEGER | Soft-delete flag |

**CRUD Operations:**

1. **Create Deck:**
   ```dart
   Future<Deck> createDeck(String name, String category) async {
     final deckId = Uuid().v4();
     final now = DateTime.now();
     
     await db.insert('decks', {
       'id': deckId,
       'user_id': 'default-user',
       'name': name,
       'category': category,
       'total_cards': 0,
       'due_cards': 0,
       'daily_limit_cards': 20,
       'is_deleted': 0,
       'created_at': now.toIso8601String(),
       'updated_at': now.toIso8601String(),
       'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
       'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
     });
     return Deck(...);
   }
   ```

2. **Read Decks:**
   ```dart
   Future<List<Deck>> getDecksByUser(String userId) async {
     final result = await db.query(
       'decks',
       where: 'user_id = ? AND is_deleted = 0',
       whereArgs: [userId],
       orderBy: 'updated_at DESC',
     );
     return result.map((m) => Deck.fromMap(m)).toList();
   }
   ```

3. **Create Card:**
   ```dart
   Future<Card> createCard(String deckId, String frontText, String backText) async {
     final cardId = Uuid().v4();
     final now = DateTime.now();
     
     await db.insert('cards', {
       'id': cardId,
       'deck_id': deckId,
       'front_text': frontText,
       'back_text': backText,
       'fsrs_stability_days': 0.0,  // New card
       'fsrs_difficulty': 0.5,       // Neutral
       'fsrs_retention_prob': 1.0,   // Unknown, assume 100%
       'next_review_at_unix': 0,     // Review immediately
       'is_new': 1,
       'is_deleted': 0,
       'created_at': now.toIso8601String(),
       'updated_at': now.toIso8601String(),
       'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
       'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
     });
     
     // Increment deck.total_cards
     await _incrementDeckCardCount(deckId);
     return Card(...);
   }
   ```

4. **Update Card (after review):**
   ```dart
   Future<void> updateCardAfterReview(String cardId, FSRSUpdateResult result) async {
     final now = DateTime.now();
     
     await db.update(
       'cards',
       {
         'fsrs_stability_days': result.newStability,
         'fsrs_difficulty': result.newDifficulty,
         'fsrs_retention_prob': result.newRetention,
         'next_review_at_unix': result.nextReviewAt,
         'last_review_at_unix': now.millisecondsSinceEpoch ~/ 1000,
         'is_new': 0,
         'updated_at': now.toIso8601String(),
         'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
       },
       where: 'id = ?',
       whereArgs: [cardId],
     );
   }
   ```

5. **Delete Card (Soft-Delete):**
   ```dart
   Future<void> deleteCard(String cardId) async {
     final now = DateTime.now();
     
     await db.update(
       'cards',
       {
         'is_deleted': 1,
         'updated_at': now.toIso8601String(),
         'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
       },
       where: 'id = ?',
       whereArgs: [cardId],
     );
     
     // Decrement deck.total_cards
     // (handled by view or trigger in V1.1)
   }
   ```

**Implementation Checklist:**

- [ ] `lib/domain/entities/deck.dart` – Dart model
- [ ] `lib/domain/entities/card.dart` – Dart model
- [ ] `lib/data/models/deck_model.dart` – Mapping to/from JSON
- [ ] `lib/data/models/card_model.dart` – Mapping to/from JSON
- [ ] `lib/data/repositories/deck_repository_impl.dart` – All CRUD
- [ ] `lib/data/repositories/card_repository_impl.dart` – All CRUD
- [ ] `test/data/repositories/deck_repository_test.dart` – Unit tests
- [ ] `test/data/repositories/card_repository_test.dart` – Unit tests

**Test Cases:**

| Test | Input | Expected Output | Status |
|------|-------|-----------------|--------|
| Create deck | name="Quranic" | deckId created, total_cards=0 | ⏳ |
| Read decks | user_id='default-user' | List of decks for user | ⏳ |
| Create card | frontText="...", deckId="..." | Card created, is_new=1, S=0.0 | ⏳ |
| Update card | cardId, FSRSUpdateResult | S/D/R updated, next_review set | ⏳ |
| Delete card (soft) | cardId | is_deleted=1, not visible in queries | ⏳ |
| Concurrent updates | 10 cards updated simultaneously | All updates succeed, no data loss | ⏳ |

---

### Feature F003: SQLite + PRAGMA (T1/T2/T3)

**Description (from PRD v1.6):**
Configure SQLite database engine with optimized PRAGMA settings per device tier. PRAGMA tuning ensures each tier (Flagship, Mid-range, Budget) achieves target performance without excessive memory or battery drain.

**Why PRAGMA Matters:**
- **T1 Flagship:** Can afford aggressive settings (large cache, frequent checkpoints) → fast queries
- **T2 Mid-range:** Balanced trade-off between performance and resource usage
- **T3 Budget:** Conservative settings for slow eMMC storage + limited RAM

**PRAGMA Configuration (from DATABASE_SCHEMA v1.0):**

**Universal (All Tiers):**

```sql
PRAGMA journal_mode = WAL;                    -- Write-Ahead Logging (safer, faster)
PRAGMA synchronous = NORMAL;                  -- Balanced: not paranoid, not risky
PRAGMA cache_size = -32000;                   -- 32MB page cache
PRAGMA foreign_keys = ON;                     -- Enforce referential integrity
PRAGMA temp_store = MEMORY;                   -- Temp tables in RAM (faster)
PRAGMA locking_mode = NORMAL;                 -- Allow concurrent reads during writes
PRAGMA busy_timeout = 5000;                   -- 5s timeout for lock contention
```

**T1 Flagship (Snapdragon 870+, 8GB+ RAM):**

```sql
PRAGMA wal_autocheckpoint = 1000;             -- Checkpoint after 1000 pages (~4MB)
PRAGMA mmap_size = 268435456;                 -- 256MB memory-mapped I/O
PRAGMA page_size = 4096;                      -- Standard 4KB pages
```

**Rationale:** Aggressive settings leverage high RAM; frequent checkpoints minimize WAL file size.

**T2 Mid-range (Snapdragon 680-750, 3-4GB RAM):**

```sql
PRAGMA wal_autocheckpoint = 500;              -- Checkpoint after 500 pages (~2MB)
PRAGMA mmap_size = 134217728;                 -- 128MB memory-mapped I/O
PRAGMA page_size = 4096;
```

**Rationale:** Balanced checkpointing; moderate mmap prevents memory bloat.

**T3 Budget (MediaTek Helio G80, 2-4GB RAM, slow eMMC):**

```sql
PRAGMA wal_autocheckpoint = 100;              -- Checkpoint after 100 pages (~400KB)
-- PRAGMA mmap_size = 0;                      -- Reduced mmap (default 32MB)
PRAGMA page_size = 4096;
PRAGMA optimize;                              -- Run query optimizer
PRAGMA analysis_limit = 1000;                 -- Limit analysis (slow storage)
```

**Rationale:** Conservative settings for slow storage; `optimize` improves query plans; reduced mmap saves RAM.

**Implementation (database_client.dart):**

```dart
class DatabaseClient {
  Future<void> initializeDatabase() async {
    final String deviceTier = await _detectDeviceTier();
    
    // Universal PRAGMA
    await db.execute('PRAGMA journal_mode = WAL');
    await db.execute('PRAGMA synchronous = NORMAL');
    await db.execute('PRAGMA cache_size = -32000');
    await db.execute('PRAGMA foreign_keys = ON');
    await db.execute('PRAGMA temp_store = MEMORY');
    await db.execute('PRAGMA locking_mode = NORMAL');
    await db.execute('PRAGMA busy_timeout = 5000');
    
    // Device-tier specific
    switch (deviceTier) {
      case 'T1':
        await db.execute('PRAGMA wal_autocheckpoint = 1000');
        await db.execute('PRAGMA mmap_size = 268435456');
        break;
      case 'T2':
        await db.execute('PRAGMA wal_autocheckpoint = 500');
        await db.execute('PRAGMA mmap_size = 134217728');
        break;
      case 'T3':
        await db.execute('PRAGMA wal_autocheckpoint = 100');
        // mmap_size defaults to 32MB if not set
        await db.execute('PRAGMA optimize');
        await db.execute('PRAGMA analysis_limit = 1000');
        break;
    }
    
    // Verify settings
    final result = await db.query('PRAGMA integrity_check');
    assert(result.first['integrity_check'] == 'ok');
  }
}
```

**Performance Targets:**

| Device | Query | Target Latency | Baseline |
|--------|-------|-----------------|----------|
| T1 | Due cards | <5ms | WAL + large cache + aggressive checkpoint |
| T2 | Due cards | <15ms | Balanced WAL settings |
| T3 | Due cards | <40ms (p95) | Conservative checkpoint on eMMC |
| T1 | Stats aggregation | <50ms | Optimized query plan |
| T3 | Stats aggregation | <100ms | `PRAGMA optimize` helps |

**Implementation Checklist:**

- [ ] `lib/data/datasources/local/database_client.dart` – PRAGMA initialization
- [ ] Device tier detection in `_detectDeviceTier()` method
- [ ] Tier-specific PRAGMA applied at app startup
- [ ] Performance benchmarks recorded (all queries meet targets)
- [ ] `PRAGMA integrity_check` passes after init
- [ ] WAL mode verified: `PRAGMA journal_mode` returns 'wal'

**Verification:**

```bash
# On device/emulator, check PRAGMA settings:
adb shell sqlite3 /data/data/com.qflow.app/databases/qflow.db
sqlite> PRAGMA wal_autocheckpoint;           // Should match tier
sqlite> PRAGMA synchronous;                  // Should be 2 (NORMAL)
sqlite> PRAGMA foreign_keys;                 // Should be 1 (ON)
sqlite> PRAGMA integrity_check;              // Should return 'ok'
```

---

### Feature F013: Offline Sync Metadata (V1.1-Ready Schema)

**Description (from PRD v1.6):**
Prepare database schema with sync metadata columns (sync_status, created_at_unix, updated_at_unix, is_deleted) to enable future cloud sync in V1.1+. In V1.0, these columns are populated but sync is not active.

**Why This Feature Matters:**
- **V1.0 is V1.1-ready** – No schema migration needed for cloud sync
- **Sync metadata** allows conflict resolution via Last-Write-Wins (LWW)
- **Soft-delete support** – Deletions don't lose data; can recover if sync conflicts

**Schema Changes (from DATABASE_SCHEMA v1.0):**

**Every table includes:**

| Column | Type | Purpose |
|--------|------|---------|
| `id_sync_status` | TEXT | 'local' \| 'synced' \| 'pending' \| 'conflict' |
| `created_at` | TEXT | ISO8601 timestamp (human-readable) |
| `updated_at` | TEXT | ISO8601 timestamp (human-readable) |
| `created_at_unix` | INTEGER | Unix epoch (efficient sorting) |
| `updated_at_unix` | INTEGER | Unix epoch (efficient sorting) |
| `is_deleted` | INTEGER | 1 = soft-deleted (not visible by default) |

**sync_queue Table (New):**

Purpose: Queue of changes ready to sync to cloud (V1.1+).

```sql
CREATE TABLE sync_queue (
  id TEXT PRIMARY KEY,
  entity_type TEXT NOT NULL,                 -- 'cards', 'decks', 'reviews', etc.
  entity_id TEXT NOT NULL,
  operation TEXT NOT NULL,                   -- 'create', 'update', 'delete'
  payload TEXT NOT NULL,                     -- JSON-serialized entity
  id_sync_status TEXT DEFAULT 'pending',     -- 'pending', 'syncing', 'synced', 'error'
  retry_count INTEGER DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  
  FOREIGN KEY (entity_id) REFERENCES cards(id) ON DELETE CASCADE
  -- or appropriate entity table
);
```

**Conflict Resolution Strategy (V1.1+):**

**Last-Write-Wins (LWW):**
- Compare `updated_at_unix` on device vs. cloud
- Cloud's timestamp wins if later
- Enable merge without manual intervention

**Example Sync Payload (JSON):**

```json
{
  "entity_type": "cards",
  "entity_id": "card-001-uuid",
  "operation": "update",
  "payload": {
    "id": "card-001-uuid",
    "deck_id": "deck-001-uuid",
    "front_text": "اَلْفَاتِحَةُ",
    "back_text": "The Opening Surah",
    "fsrs_stability_days": 10.5,
    "fsrs_difficulty": 0.45,
    "next_review_at_unix": 1692288000,
    "is_deleted": 0,
    "updated_at_unix": 1692201600,
    "id_sync_status": "synced"
  }
}
```

**Implementation for V1.0:**

- **All tables:** Add sync metadata columns (created_at, updated_at, is_deleted, etc.)
- **sync_queue table:** Create (but do not populate except for testing)
- **Default values:** `id_sync_status = 'local'` (not yet synced)
- **V1.1 readiness:** Queries can be extended to filter synced status

**Verification Checklist:**

- [ ] All tables have sync metadata columns (created_at, updated_at_unix, etc.)
- [ ] sync_queue table created with correct schema
- [ ] New records default to `id_sync_status = 'local'`
- [ ] Soft-delete visible: `SELECT * FROM cards WHERE is_deleted = 0` (excludes deleted)
- [ ] Soft-delete history: `SELECT * FROM cards WHERE is_deleted = 1` (recovery view)

**Example Queries:**

```sql
-- Active cards (soft-delete aware)
SELECT * FROM cards
WHERE deck_id = 'deck-001'
  AND is_deleted = 0
  AND next_review_at_unix <= unixepoch('now');

-- Sync queue (V1.1+)
SELECT * FROM sync_queue
WHERE id_sync_status = 'pending'
ORDER BY created_at_unix ASC;

-- Conflict detection (V1.1+)
SELECT * FROM cards
WHERE updated_at_unix > 1692201600
  AND id_sync_status = 'synced';  -- Recently synced, check for conflicts
```

---

## 📋 DAILY STANDUP TEMPLATE

Use this template each morning to track progress and blockers.

### WEEK 1 – DAY 1

**Date:** [e.g., Mon Aug 13, 2026]

**What I Accomplished Yesterday:**
- N/A (Day 1)

**What I'm Working On Today:**
- [ ] Create SQLite database file and V001_initial_schema.sql
- [ ] Define users, decks, cards, reviews tables
- [ ] Implement database_init.dart (schema execution)
- [ ] Verify: 4 core tables created, schema valid

**Blockers/Risks:**
- None yet

**Time Tracking:**
- Planned: 8 hours
- Actual: ___ hours

---

### WEEK 1 – DAY 2

**Date:** [e.g., Tue Aug 14, 2026]

**What I Accomplished Yesterday:**
- [x] Core tables created (users, decks, cards, reviews)
- [x] V001_initial_schema.sql finalized
- [x] database_init.dart implemented

**What I'm Working On Today:**
- [ ] Create audio & metadata tables (audio_files, waveforms, qaris)
- [ ] Create system tables (settings, statistics, sync_queue, migrations)
- [ ] Implement all 9 indexes for query optimization
- [ ] Verify: All 11 tables created, integrity check passes

**Blockers/Risks:**
- None

**Time Tracking:**
- Planned: 8 hours
- Actual: ___ hours

---

### [Repeat for Days 3-10]

---

## ⚠️ RISK MITIGATION

### Risk 1: FSRS Formula Implementation Bug

**Likelihood:** Medium  
**Impact:** Critical (entire app's scheduling logic broken)  
**Detection:** Unit test failures; FSRS examples don't match expected outputs

**Mitigation Steps:**
1. **Validate coefficient sign:** D update uses `-0.5 × (D - 0.5)`, not `+0.5 × ...` ✓
2. **Validate confidence multipliers:** q=5→1.77×, q=3→1.26×, q=0→0.1× ✓
3. **Validate clamping:** S ∈ [1.0, 36500.0], D ∈ [0.0, 1.0], R ∈ [0.0, 1.0] ✓
4. **Run 15 unit test scenarios:** All pass, especially edge cases (new card, high stability, incorrect) ✓
5. **Regression testing:** Add FSRS tests to CI/CD pipeline (Week 6)

**Owner:** Solo Developer  
**Check-in:** End of Day 7 (FSRS formula complete)

---

### Risk 2: Database Corruption on T3 (Budget Device)

**Likelihood:** Low  
**Impact:** High (app unusable; data loss)  
**Detection:** `PRAGMA integrity_check` fails; app crashes at startup

**Mitigation Steps:**
1. **Enable WAL mode:** PRAGMA journal_mode = WAL (atomic writes) ✓
2. **Conservative autocheckpoint:** T3 = 100 pages (~400KB) to minimize WAL file ✓
3. **Test thoroughly on T3:** Profile on emulator simulating eMMC speed (Day 4-5)
4. **Backup/restore mechanism:** Manual backup via adb (Week 5, F012)
5. **WAL recovery:** Implement recovery logic if WAL corrupted (Day 5)

**Owner:** Solo Developer  
**Check-in:** End of Day 5 (PRAGMA applied) + Day 10 (benchmarked)

---

### Risk 3: Query Performance Timeout on T3

**Likelihood:** Medium  
**Impact:** High (UI freezes during due card fetch)  
**Detection:** Profiler shows query >40ms p95; frame drops in Studio

**Mitigation Steps:**
1. **Create indexes early:** All 9 indexes created by Day 4 ✓
2. **Profile due cards query:** Measure on T3 emulator (Day 9)
3. **Optimize if needed:** Add partial indexes (e.g., WHERE is_deleted = 0), query hints
4. **Accept 30 FPS on T3:** PRAGMA optimize may not achieve T1's performance; target 30 FPS instead
5. **Cache strategy:** Consider caching due cards in memory (Week 3)

**Owner:** Solo Developer  
**Check-in:** End of Day 9 (performance benchmarked)

---

### Risk 4: NLP Harakat Regex Incomplete

**Likelihood:** Low  
**Impact:** Medium (text matching fails for some harakat marks)  
**Detection:** Unit test failures; users report matching errors

**Mitigation Steps:**
1. **Comprehensive regex:** [U+064B-U+065F, U+0670] covers all 18 Quranic diacritics ✓
2. **25+ test cases:** Arabic text with all harakat marks included (Phase 2, Day 8)
3. **Edge cases:** Test empty harakat, mixed harakat, malformed characters
4. **Fallback:** If harakat not stripped, Levenshtein ratio still works (lower score, but no crash)

**Owner:** Solo Developer (implementation), Phase 2 (testing)  
**Check-in:** Phase 2, Day 8 (NLP unit tests)

---

### Risk 5: Startup Time >3 Seconds

**Likelihood:** Low  
**Impact:** Medium (poor user experience; App Store guideline risk)  
**Detection:** Profiler shows app initialization >3s; users perceive lag

**Mitigation Steps:**
1. **Measure early:** Profile startup (Day 10) on T1/T2/T3
2. **Identify bottlenecks:** Database init? FSRS calculation? Asset loading?
3. **Lazy load if needed:** Defer non-critical initialization (settings, fixtures)
4. **Target:** Phase 1 ≤3s including DB schema creation + default user creation
5. **Phase 2+:** May slightly increase with NLP + UI; re-profile at each phase

**Owner:** Solo Developer  
**Check-in:** End of Day 10 (startup benchmarked)

---

### Risk 6: Default User Not Created on First Launch

**Likelihood:** Low  
**Impact:** High (app crashes; user sees database error)  
**Detection:** App startup fails; "default-user" not in users table

**Mitigation Steps:**
1. **Atomic insert:** Wrap in transaction; rollback if fail
2. **Idempotency check:** Query `COUNT(*) FROM users`; only insert if count == 0
3. **Test on fresh install:** Delete app data and re-launch to verify flow
4. **Fallback:** If insert fails, show user-friendly error (Week 4+)

**Owner:** Solo Developer  
**Check-in:** End of Day 5 (default user created in unit tests)

---

## 📊 TESTING STRATEGY

### Unit Tests (Dart/Flutter Test Framework)

**Scope:** Pure functions, FSRS algorithm, CRUD operations

**Coverage Target:** ≥90% for Phase 1 code

**Test Files:**

| File | Test Count | Target Pass |
|------|-----------|-------------|
| `test/domain/usecases/fsrs_calculator_test.dart` | 15 | 15/15 |
| `test/data/repositories/deck_repository_test.dart` | 8 | 8/8 |
| `test/data/repositories/card_repository_test.dart` | 10 | 10/10 |
| `test/data/datasources/local/database_client_test.dart` | 6 | 6/6 |
| **TOTAL** | **39** | **39/39** |

**Execution:**

```bash
flutter test test/ -v --coverage
# Expected output: All tests PASS, coverage >90%
```

### Integration Tests

**Scope:** Database init → CRUD → FSRS → Persistence

**Test Scenarios:**

1. **Fresh install:** App creates database, default user, settings ✓
2. **Deck creation:** Create deck → verify total_cards=0 ✓
3. **Card creation:** Create card → verify is_new=1, S=0.0 ✓
4. **Review workflow:** Simulate card review → FSRS update → next_review changed ✓
5. **Soft delete:** Delete card → is_deleted=1, hidden from due queries ✓

**Execution:**

```bash
flutter test integration_test/ -v
# Expected: All scenarios PASS, end-to-end flow verified
```

### Performance Benchmarks

**Tools:** Android Profiler (Logcat, Memory, CPU), flutter_benchmark

**Metrics:**

| Query | T1 Target | T2 Target | T3 Target | Measured |
|-------|-----------|-----------|-----------|----------|
| Due cards | <10ms | <20ms | <40ms (p95) | ___ms |
| Stats aggregation | <50ms | <100ms | <100ms | ___ms |
| Search cards | <100ms | <150ms | <200ms | ___ms |
| Sync queue filter | <5ms | <5ms | <5ms | ___ms |

**Profiling Workflow (Day 10):**

```bash
# T3 Budget Device Simulation
# Emulator with limited CPU/Memory

flutter run --profile -d [T3_emulator]

# In app:
# 1. Open Study screen (triggers due card query)
# 2. Open Stats (triggers aggregation query)
# 3. Search for card (triggers LIKE query)
# 4. Observe Android Profiler latencies

# Capture screenshot of Profiler showing p95 latencies
```

---

## 📈 CODE METRICS

### Coverage Target: ≥90% for Phase 1

**File Breakdown:**

| File | LOC | Coverage Target | Type |
|------|-----|-----------------|------|
| `fsrs_calculator.dart` | 100 | 100% | Core logic |
| `fsrs_isolate.dart` | 30 | 100% | Wrapper |
| `database_client.dart` | 150 | 90% | Database layer |
| `database_init.dart` | 80 | 95% | Initialization |
| `deck_repository_impl.dart` | 120 | 85% | CRUD |
| `card_repository_impl.dart` | 150 | 85% | CRUD |
| `device_info_service.dart` | 50 | 90% | Device detection |
| **TOTAL** | **680** | **>90%** | |

### Code Quality Standards

- **No TODO/FIXME:** All complex logic documented in comments
- **Naming:** camelCase for functions, PascalCase for classes
- **Comments:** FSRS formula steps explained; PRAGMA rationale noted
- **Error handling:** Try-catch around database operations; graceful fallback
- **Logging:** Debug output for database init, PRAGMA application, startup time

### Self-Review Checklist (Day 10)

- [ ] All code follows Dart style guide
- [ ] Comments explain "why" (not just "what")
- [ ] No unused imports or variables
- [ ] Error messages are user-friendly (no stack traces in release)
- [ ] Null-safety: `?` and `!` used correctly; no nullability issues
- [ ] Async/await: No unhandled Future exceptions

---

## ✅ PHASE EXIT CRITERIA

**All items below must be checked before proceeding to Phase 2.**

### Database Schema Completion

- [ ] All 11 tables created (users, decks, cards, reviews, audio_files, waveforms, qaris, settings, statistics, sync_queue, migrations)
- [ ] All columns present with correct data types (REAL for stability, INTEGER for unix timestamps, TEXT for UUIDs)
- [ ] All indexes created (9 total, including next_review_at_unix, frozen_until_unix, etc.)
- [ ] Foreign keys enforced (PRAGMA foreign_keys = ON)
- [ ] Soft-delete columns present (is_deleted, all tables)
- [ ] Sync metadata columns present (sync_status, created_at_unix, updated_at_unix, all tables)
- [ ] `PRAGMA integrity_check` returns 'ok' (no schema corruption)

### FSRS Algorithm Completion

- [ ] FSRS formula implemented in pure Dart (fsrs_calculator.dart)
- [ ] Confidence multipliers correct: q=5→1.77×, q=3→1.26×, q=1→0.6×, q=0→0.1×
- [ ] Retention decay formula: R = exp(ln(0.9) × elapsed_days / S)
- [ ] Difficulty update: H = -0.5 × (D - 0.5) × (q - 3) / 3.0, clamped to [0.0, 1.0]
- [ ] Interval calculation: S_new for correct, 1/3/7 days for incorrect
- [ ] Isolate wrapper working (non-blocking computation)
- [ ] **15/15 unit test scenarios PASS** (new card, existing card, edge cases)
- [ ] FSRS results match expected values in all test cases

### Device Tier Optimization

- [ ] Device tier detection working (T1, T2, T3)
- [ ] Device tier stored in users.device_tier column
- [ ] PRAGMA per tier applied at app startup
- [ ] T1 settings: wal_autocheckpoint=1000, mmap_size=256MB ✓
- [ ] T2 settings: wal_autocheckpoint=500, mmap_size=128MB ✓
- [ ] T3 settings: wal_autocheckpoint=100, PRAGMA optimize ✓

### Performance & Scalability

- [ ] Startup time ≤3 seconds (including DB init + default user creation)
- [ ] Due cards query: T1 <10ms, T2 <20ms, T3 <40ms p95
- [ ] Statistics aggregation: T1 <50ms, T3 <100ms
- [ ] Query latencies measured with Android Profiler (evidence: screenshot)
- [ ] No memory leaks detected during startup
- [ ] Memory idle <140MB on T3

### Test Data & Fixtures

- [ ] Test fixtures loaded (3 decks, 225 cards, 5 qaris)
- [ ] Sample decks: Quranic verses (50 cards), English vocabulary (100 cards), Islamic science (75 cards)
- [ ] Sample cards with variety: new, learning, mature + easy, medium, hard
- [ ] Fixture loader runs without errors (seed_database.dart)
- [ ] Queries against fixtures return correct row counts

### Code Quality & Testing

- [ ] Unit test coverage ≥90% (39/39 tests passing)
- [ ] Integration tests pass (E2E database flow verified)
- [ ] No TODO/FIXME comments left in code
- [ ] Code follows Dart style guide (dart analyze reports no issues)
- [ ] All FSRS examples validated against expected outputs
- [ ] Error handling present for database operations (try-catch)

### Documentation & Commit

- [ ] Code comments explain FSRS formula steps and PRAGMA rationale
- [ ] README.md updated with Phase 1 deliverables
- [ ] Commit message: `feat(phase1): Database schema, FSRS algorithm, fixtures complete`
- [ ] Git log shows atomic commits (not squashed, with clear messages)
- [ ] Performance benchmarks documented (latencies per query, per tier)

### Sign-Off

| Item | Owner | Status | Date |
|------|-------|--------|------|
| Database Schema | Developer | ✅ | EOD Week 2 |
| FSRS Algorithm | Developer | ✅ | EOD Week 2 |
| Unit Tests (15/15) | Developer | ✅ | EOD Week 2 |
| Performance Benchmarks | Developer | ✅ | EOD Week 2 |
| Phase 1 Exit Checklist | Developer | ✅ | EOD Week 2 |

**Decision: Proceed to Phase 2?** **YES** ✅ (if all items checked)

---

## 🚀 TRANSITION TO NEXT PHASE

### What Phase 2 Depends On

Phase 2 (Core NLP & Review Logic, Weeks 2-3) requires:
- ✅ Phase 1 database fully operational (all 11 tables, PRAGMA applied, startup <3s)
- ✅ FSRS 4.5 algorithm tested and validated (15/15 unit tests pass)
- ✅ Device tier detection working (stored in users.device_tier)
- ✅ Test data fixtures available for Phase 2 testing

### Handoff Checklist

**Day 1 of Phase 2:**

- [ ] Pull latest code from git (Phase 1 commits merged)
- [ ] Verify Phase 1 exit criteria still pass (re-run unit tests)
- [ ] Review Phase 2 overview in ROADMAP_PHASE_2.md
- [ ] Set up Phase 2 project structure (new packages: domain/entities, domain/usecases, etc.)
- [ ] Plan NLP pipeline architecture (Levenshtein, cloze, harakat)

### Files & Artifacts Produced in Phase 1

**Database:**
- `/data/data/com.qflow.app/databases/qflow.db` (SQLite file, ~5MB with fixtures)
- `migrations/V001_initial_schema.sql` (DDL script, for reference)

**Code:**
- `lib/data/datasources/local/database_init.dart`
- `lib/data/datasources/local/database_client.dart`
- `lib/domain/usecases/fsrs_calculator.dart`
- `lib/data/repositories/fsrs_isolate.dart`
- `lib/domain/entities/deck.dart`, `card.dart`
- `lib/data/models/deck_model.dart`, `card_model.dart`
- `lib/data/repositories/deck_repository_impl.dart`
- `lib/data/repositories/card_repository_impl.dart`
- `lib/services/device_info_service.dart`

**Tests:**
- `test/domain/usecases/fsrs_calculator_test.dart` (15 cases)
- `test/data/repositories/deck_repository_test.dart`
- `test/data/repositories/card_repository_test.dart`
- `test/data/datasources/local/database_client_test.dart`
- `test/fixtures/test_data.dart`

**Documentation:**
- This ROADMAP_PHASE_1.md
- Performance benchmark report (latencies, screenshots)
- Phase 1 sign-off checklist (completed)

### Next Steps (Phase 2)

1. **NLP Text Matching (Days 6-8 of Phase 2):**
   - Implement Levenshtein distance algorithm
   - Harakat stripping regex [U+064B-U+065F, U+0670]
   - 25+ Arabic unit test cases

2. **Cloze Deletion (Days 6-8 of Phase 2):**
   - Parse [cloze-deletion] markers in front_text
   - Extract expected answers

3. **Card Review Workflow (Days 8-10 of Phase 2):**
   - Query due cards (next_review_at_unix ≤ now)
   - User inputs answer; NLP validates
   - FSRS recalculates interval
   - Check amortisation; apply frozen_until if needed

4. **UI Scaffolding (Days 6-10 of Phase 2):**
   - Tab navigation (Home, Study, Stats, Settings)
   - Home screen (deck list)
   - Deck overview (stats summary)
   - Review mode (card display + score input)

---

## 📚 REFERENCES & LINKS

### Source Documents

- **PRD.md v1.6** – Product requirements, success metrics, scope
- **DATABASE_SCHEMA.md v1.0** – 11 tables, PRAGMA, indexes
- **LOGIC_FLOW.md v1.0** – FSRS algorithm, NLP pipeline, flows
- **TDD.md v1.0** – Technical architecture, tech stack
- **BLUEPRINT_ROADMAP.md v1.0** – Master implementation guide
- **ALASAN_FILE_ROADMAP_DIPECAH.txt** – Roadmap structure rationale

### External References

- **FSRS 4.5:** https://github.com/open-spaced-repetition/free-spaced-repetition-scheduler
- **Levenshtein Distance:** https://en.wikipedia.org/wiki/Levenshtein_distance
- **SQLite PRAGMA:** https://www.sqlite.org/pragma.html
- **SQLite WAL Mode:** https://www.sqlite.org/wal.html
- **Flutter Testing:** https://flutter.dev/docs/testing
- **Dart Isolate:** https://dart.dev/guides/language/concurrency

---

## 📝 VERSION HISTORY

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-08-13 | Initial roadmap – Foundation & Database (Weeks 1-2) |

---

## ✨ FINAL NOTES

This Phase 1 roadmap is your **daily companion** for the next two weeks. Print it, bookmark it, reference it constantly. Each day, update the Daily Standup section and track progress against the checklist.

**Remember:**
- Phase 1 is the foundation; get it right, and Phases 2-5 flow smoothly.
- FSRS is the heart; test it ruthlessly (15 unit tests, not just 5).
- Device tiers matter; benchmark on T3 early, not Week 6 (when it's too late).
- Documentation is part of quality; explain your PRAGMA choices, your algorithm steps.

**Trust your plan. Build Q-Flow. Make it great.**

---

**END OF ROADMAP_PHASE_1.md v1.0**

*Created by: M. Arif Aulia (Solo Developer)*  
*Date: 2026-08-13*  
*Status: ✅ Ready for Week 1 Execution*
