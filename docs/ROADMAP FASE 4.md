# ROADMAP PHASE 4 — Q-Flow v1.0

**Analytics, Settings, Import/Export & Amortisation – Weeks 4-6**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Phase** | Phase 4 – Statistics & Settings, Import/Export & Backlog Amortisation |
| **Document Version** | 1.0 (Initial Roadmap) |
| **Created Date** | 2026-08-13 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ READY FOR EXECUTION |
| **Duration** | Weeks 4-6 (15 business days) |
| **Features Covered** | F009, F012, F014, F015, F008 (Finalization) |
| **Phase Alignment** | BLUEPRINT_ROADMAP.md (Master Guide) |
| **Document References** | PRD v1.6, DATABASE_SCHEMA v1.0, LOGIC_FLOW v1.0, HALAMAN.md, API_CONTRACT v1.0, TDD v1.0 |
| **Dependency Status** | Phase 1-3 COMPLETED (Database, FSRS, NLP, Audio all working) |

---

## 📋 EXECUTIVE SUMMARY

### Phase Objective

Implement **analytics dashboard** with real-time statistics, **user preferences management** with persistent settings, **deck portability** via JSON import/export, **backlog recovery** through intelligent amortisation, and **first-run experience** including onboarding tutorial. This phase transforms Q-Flow from a functional prototype into a polished, feature-complete application ready for beta testing.

### Why This Phase Matters

- **Statistics dashboard (F009)** – Users need visibility into their learning progress (retention rate, ease factor, daily streak) to stay motivated; aggregations must be <50ms on T1, <100ms on T3
- **Settings & preferences (F014)** – Customization (language, theme, FSRS params, audio settings) improves UX; must persist across app restarts and apply immediately
- **Import/Export (F012)** – Deck portability allows sharing between users, backup to external storage, and migration from other Quran apps; JSON roundtrip must preserve 100% data integrity
- **Backlog amortisation (F008 finalization)** – Users with >50 overdue cards face burnout; dynamic frozen_until calculation softens the penalty without harsh restrictions
- **Onboarding & Tutorial (F015)** – First-time users need guidance; splash screen, language selection, and 3-slide tutorial establish context and reduce adoption friction

### Features Included

| Feature ID | Feature Name | Priority | Weeks | Status |
|------------|-------------|----------|--------|--------|
| **F009** | Statistics Dashboard (SQL aggregations, charts) | P1 | 4 | Core stats dashboard |
| **F014** | Settings & Preferences (Language, theme, FSRS, audio) | P1 | 4-5 | Persistent user preferences |
| **F012** | Deck Import/Export (JSON + CSV fallback) | P1 | 5-6 | Deck portability |
| **F015** | Onboarding & Tutorial (Splash, welcome, 3-slide flow) | P1 | 5-6 | First-run experience |
| **F008** | Backlog Amortisation (Finalization) | P0 | 5 | Dynamic frozen_until calculation |

### Success Criteria (Measurable)

- ✅ Statistics dashboard renders in **<50ms (T1) / <100ms (T3)**
- ✅ All preference changes persist across app restarts and kill/resume cycles
- ✅ Theme change applies immediately to all screens without app restart
- ✅ Language change updates all UI text (i18n framework working) within <1s
- ✅ Settings validation prevents invalid values (retention 0.0-1.0, bitrate 32-128 kbps, max stability 36-40 days)
- ✅ JSON export/import roundtrip preserves 100% deck integrity (cards match exactly, harakat preserved)
- ✅ Backlog amortisation applies frozen_until without harsh penalties; amortised cards reviewable after interval expires
- ✅ Onboarding flow guides new users; can be skipped; tutorial accessible from help menu
- ✅ Sample deck ("Vocabulary" / "تعريف") created on first run
- ✅ Code coverage for analytics, settings, import/export ≥80%

### Estimated Timeline

- **Week 4:** Statistics dashboard (Days 1-5) + Settings UI skeleton (Days 4-5)
- **Week 5:** Settings finalization + Backlog amortisation + Import/Export (Days 6-10)
- **Week 6:** Onboarding flow + First-run experience + Integration testing + Phase exit criteria (Days 11-15)
- **Gate:** Phase 4 sign-off checklist at end of Week 6

### Dependency Status

- **Prerequisites:** Phases 1-3 COMPLETE (Database, FSRS 4.5, NLP, Audio, UI scaffold all working)
- **Unlocks:** Phase 5 (Testing & Device Matrix), Phase 6 (Security & DRP), Phase 7 (Beta), Phase 8 (Release)
- **Critical path:** Statistics queries must be fast before proceeding to Phase 5 testing; amortisation logic must be correct

---

## 🎯 WEEK-BY-WEEK BREAKDOWN

### WEEK 4: STATISTICS DASHBOARD & SETTINGS UI (Days 1-5)

#### Day 1-2: Statistics Repository & SQL Aggregations

**Daily Goal:** Implement statistics repository with optimized SQL queries for dashboard metrics.

**Tasks:**

1. **Statistics Repository Implementation** (lib/data/repositories/statistics_repository_impl.dart)
   
   ```dart
   // Query: Retention Rate (success reviews / total reviews)
   SELECT 
     COUNT(CASE WHEN review_score >= 3 THEN 1 END) as successful_reviews,
     COUNT(*) as total_reviews,
     (COUNT(CASE WHEN review_score >= 3 THEN 1 END) * 100.0 / COUNT(*)) as retention_percent
   FROM reviews
   WHERE user_id = 'default-user' AND reviewed_at_unix >= (unixepoch() - 86400*30)
   ```

   - Implement **retention_rate** (last 30 days, success = q >= 3)
   - Implement **ease_factor_breakdown** (distribution histogram: easy/normal/hard)
   - Implement **daily_streak** (consecutive days with ≥1 review)
   - Implement **due_cards_forecast** (cards due in next 7/14/30 days)
   - Implement **daily_study_minutes_trend** (sum review_duration per day, last 30 days)

2. **Query Optimization for T1/T2/T3**
   - Index validation: idx_reviews_user_id, idx_reviews_reviewed_at_unix, idx_cards_deck_id working
   - Benchmark queries on Redmi 9 (T3 baseline): due_cards <40ms, statistics_aggregation <100ms
   - Add LIMIT clauses to prevent full table scans on large datasets (2000+ cards)
   - Pre-compute daily statistics (store in statistics table) if real-time queries exceed 150ms

3. **Unit Tests for Aggregations** (test/unit/statistics_repository_test.dart)
   - Test retention_rate with 10 passing / 5 failing reviews → expect 66.7%
   - Test ease_factor_breakdown: 5 easy, 3 normal, 2 hard → histogram correct
   - Test daily_streak with gaps: [day1, day2, day4, day5] → expect streak 2 (day4-5)
   - Test due_cards_forecast: 10 due today, 15 due in 7 days, 20 in 14 days
   - Test with empty dataset (no reviews) → return sensible defaults (0%, empty array)

**Deliverables:**
- [ ] `lib/data/repositories/statistics_repository_impl.dart` (all aggregations)
- [ ] `lib/domain/usecases/statistics_usecase.dart` (DTO mapping, validation)
- [ ] `test/unit/statistics_repository_test.dart` (15+ test cases)
- [ ] SQL query profiles (performance baseline)

**Success Metrics (Day 2 EOD):**
- All 5 aggregation queries return correct results on test dataset
- Query latencies: T1 <50ms, T3 <100ms for all aggregations
- 15/15 unit tests passing

---

#### Day 3-4: Statistics Dashboard UI & Charts

**Daily Goal:** Build responsive statistics screen with visualizations.

**Tasks:**

1. **Statistics Screen Implementation** (lib/presentation/screens/stats_screen.dart)
   - Scaffold: 4 tabs (Overview, Retention, Ease Factor, Streak)
   - **Overview tab:**
     - Retention rate (large text, color-coded: green >70%, yellow 50-70%, red <50%)
     - Due cards forecast (horizontal bar: due today, due 7d, due 14d, due 30d)
     - Daily streak badge (icon + number + "day streak")
     - Average review time (HH:MM format)
   
   2. **Retention Chart** (line graph, last 30 days)
     - X-axis: dates, Y-axis: retention % (0-100)
     - Data source: SELECT stats_date, retention_rate FROM statistics WHERE user_id = 'default-user' ORDER BY stats_date DESC LIMIT 30
     - Library: `fl_chart` 6.0+ (lightweight Flutter charting)
   
   3. **Ease Factor Distribution** (histogram, 3 buckets)
     - Buckets: Easy (q=5,4), Normal (q=3), Hard (q=0,1,2)
     - Display as horizontal bars with counts
   
   4. **Study Streak Display**
     - Current streak (consecutive days)
     - Longest streak (all-time)
     - Visual: calendar heat map (optional, defer to V1.1)

2. **Theme Awareness**
   - Light mode: white bg, dark text, green accent for stats
   - Dark mode: dark bg, light text, cyan/lime accent
   - Seamless theme switch when user changes in settings (Week 5)

3. **Error Handling & Loading States**
   - Show loading spinner while queries execute (<100ms on T3)
   - Graceful fallback for empty dataset: "No review data yet. Start studying to see your progress."
   - Error state: "Failed to load statistics. Please try again."

**Deliverables:**
- [ ] `lib/presentation/screens/stats_screen.dart` (responsive layout, all tabs)
- [ ] `lib/presentation/widgets/stats_charts.dart` (retention line chart, ease histogram)
- [ ] `test/widget/stats_screen_test.dart` (UI tests, theme switching)
- [ ] `test/integration/stats_integration_test.dart` (data + UI)

**Success Metrics (Day 4 EOD):**
- Stats screen renders in <200ms on T1, <300ms on T3
- All charts display correctly with sample data
- Theme switching works without rebuild
- Widget tests: 10/10 passing

---

#### Day 5: Settings UI Skeleton & Navigation

**Daily Goal:** Create settings screen structure, integrate into tab navigation.

**Tasks:**

1. **Settings Screen Skeleton** (lib/presentation/screens/settings_screen.dart)
   - Tab navigation integration: Home → Study → **Stats** → **Settings**
   - Settings list layout:
     ```
     [Settings Header]
     
     APPEARANCE
     - [ ] Language: [Current] ▶  → Opens modal
     - [ ] Theme: [Auto] ▶  → Opens modal
     
     STUDY SETTINGS
     - [ ] Target Retention: [90%] ▶  → Slider modal
     - [ ] Max Stability: [36d] ▶  → Slider modal
     
     AUDIO SETTINGS
     - [ ] Autoplay Qari: [Toggle]
     - [ ] Recording Bitrate: [64 kbps] ▶  → Dropdown
     - [ ] Waveform Display: [Toggle]
     
     DEVICE INFO
     - [ ] Device Tier: [T3 Budget] (read-only)
     - [ ] Database Size: [X MB] (read-only)
     
     ACTIONS
     - [ ] Export Deck
     - [ ] Import Deck
     - [ ] About Q-Flow
     ```

2. **Modal Dialogs (Placeholders for Week 5)**
   - Modal-G: Language selection (id, en, ar)
   - Modal-H: Theme selection (light, dark, auto)
   - Modal-I: FSRS settings (retention, max stability) – V1.1, placeholder for now
   - Modal-J: Audio settings (bitrate dropdown, toggles)

3. **Navigation Integration**
   - Add SettingsScreen to MainScreen tab navigator
   - Verify all 4 tabs render: Home, Study, Stats, Settings
   - Test back navigation from settings

**Deliverables:**
- [ ] `lib/presentation/screens/settings_screen.dart` (skeleton with placeholders)
- [ ] `lib/presentation/widgets/settings_tile.dart` (reusable settings list item)
- [ ] Updated `lib/presentation/screens/main_screen.dart` (4-tab navigation)

**Success Metrics (Day 5 EOD):**
- Settings screen renders without crashes
- 4-tab navigation working: can tap between Home, Study, Stats, Settings
- All settings tiles display (even if modals not yet functional)

---

### WEEK 5: SETTINGS FINALIZATION, AMORTISATION & IMPORT/EXPORT (Days 6-10)

#### Day 6-7: Settings Repository & Persistence

**Daily Goal:** Implement settings CRUD, persistence, and real-time theme/language application.

**Tasks:**

1. **Settings Repository** (lib/data/repositories/settings_repository_impl.dart)
   - **getSetting(key: String)** → Query settings table, return SettingValue or default
   - **setSetting(key: String, value: dynamic)** → Upsert to settings table, validate
   - **getSettings()** → Return all settings as SettingsModel (DTO)
   - **resetSettings()** → Clear all settings, restore defaults

   ```sql
   -- Settings table schema (from DATABASE_SCHEMA v1.0)
   CREATE TABLE settings (
     id TEXT PRIMARY KEY,
     user_id TEXT NOT NULL UNIQUE,
     language_code TEXT DEFAULT 'id',           -- id, en, ar
     theme_mode TEXT DEFAULT 'system',          -- light, dark, system
     fsrs_target_retention REAL DEFAULT 0.9,    -- 0.0-1.0
     fsrs_max_stability REAL DEFAULT 36.0,      -- days
     audio_autoplay INTEGER DEFAULT 1,          -- boolean
     audio_recording_bitrate INTEGER DEFAULT 64, -- kbps (32-128)
     audio_waveform_display INTEGER DEFAULT 1,  -- boolean
     created_at_unix INTEGER NOT NULL,
     updated_at_unix INTEGER NOT NULL,
     id_sync_status TEXT DEFAULT 'pending',
     is_deleted INTEGER DEFAULT 0
   );
   ```

2. **Settings DTO & Validation** (lib/domain/models/settings_model.dart)
   - Language: 'id' | 'en' | 'ar' (validate with enum)
   - Theme: 'light' | 'dark' | 'system' (validate)
   - Retention: 0.0 to 1.0 (reject <0.6 or >0.99 with user warning)
   - Max stability: 10.0 to 50.0 days (reject outliers)
   - Bitrate: 32, 64, 96, 128 kbps (only predefined values)

3. **State Management Integration** (Provider 6.0+)
   - Create SettingsProvider (listen all settings changes)
   - Trigger immediate UI update when language/theme changes
   - Persist to database after each change
   - Handle offline persistence (no network required)

4. **Unit Tests** (test/unit/settings_repository_test.dart)
   - Test setSetting/getSetting roundtrip for all 8 settings
   - Test validation: reject invalid language, reject bitrate outside range
   - Test default values: app starts with sensible defaults
   - Test persistence: kill app, restart, verify settings retained
   - Test 10/10 test cases passing

**Deliverables:**
- [ ] `lib/data/repositories/settings_repository_impl.dart` (CRUD + validation)
- [ ] `lib/domain/usecases/settings_usecase.dart` (DTO mapping)
- [ ] `lib/presentation/providers/settings_provider.dart` (Provider integration)
- [ ] `test/unit/settings_repository_test.dart` (validation + persistence)

**Success Metrics (Day 7 EOD):**
- All settings CRUD operations work correctly
- Validation rejects invalid values
- Settings persist across app restart
- Provider integrates with UI without crashes
- 10/10 unit tests passing

---

#### Day 8: Settings Modals Implementation

**Daily Goal:** Implement all 4 settings modals with real-time preview.

**Tasks:**

1. **Modal-G: Language Selection** (lib/presentation/modals/language_modal.dart)
   - Options: 🇮🇩 Bahasa Indonesia, 🇬🇧 English, 🇸🇦 العربية
   - Radio buttons with current selection highlighted
   - Preview: Show sample text in selected language below options
   - On select: Update SettingsProvider → database writes → entire UI refreshes within <1s
   - Test with i18n framework (easy_localization or getx_localization)

2. **Modal-H: Theme Selection** (lib/presentation/modals/theme_modal.dart)
   - Options: ☀️ Light, 🌙 Dark, 🔄 Auto (system)
   - Visual preview: Show mini mockup of screens in selected theme
   - On select: Immediately apply to entire app (no restart)
   - Verify: All screens (home, study, stats, settings) update in real-time

3. **Modal-J: Audio Settings** (lib/presentation/modals/audio_settings_modal.dart)
   - Autoplay Qari: Toggle switch (default ON)
   - Recording Bitrate: Dropdown [32, 64, 96, 128 kbps]
   - Waveform Display: Toggle switch (default ON)
   - Validation: Warn if bitrate >64 kbps with large dataset (>2000 cards) → slower recording
   - Preview: Show estimated file size for 5-minute recording at selected bitrate

4. **Modal-I: FSRS Settings (Placeholder for V1.1)**
   - Display message: "Advanced FSRS settings coming in v1.1. Default values are tuned for most users."
   - Show current values as read-only: Target retention 90%, Max stability 36 days
   - Disable edit controls (gray out)

5. **Modal Styling & Behavior**
   - Modal size: 90% screen width, centered
   - Background: Blurred (if theme supports), semi-transparent
   - Buttons: [Cancel] [Save], Save only enabled if value changed
   - On Cancel: Discard changes, close modal
   - On Save: Write to database, update provider, notify all listeners, close modal

**Deliverables:**
- [ ] `lib/presentation/modals/language_modal.dart`
- [ ] `lib/presentation/modals/theme_modal.dart`
- [ ] `lib/presentation/modals/audio_settings_modal.dart`
- [ ] `lib/presentation/screens/settings_screen.dart` (updated with modal launches)
- [ ] `test/widget/settings_modals_test.dart` (modal rendering, save/cancel logic)

**Success Metrics (Day 8 EOD):**
- All 4 modals render without crashes
- Settings changes persist after modal close
- Theme change applies immediately to all screens
- Language change updates all text within 1s
- Widget tests: 15/15 passing

---

#### Day 9-10: Backlog Amortisation Finalization & Import/Export

**Daily Goal:** Complete amortisation engine and deck import/export functionality.

**Tasks:**

1. **Backlog Amortisation Engine Finalization** (lib/domain/usecases/amortisation_usecase.dart)
   - Refine frozen_until calculation (from LOGIC_FLOW v1.0):
     ```
     IF overdue_cards > 50:
       frozen_interval_days = overdue_cards / 20
       frozen_until_unix = now_unix + (frozen_interval_days * 86400)
       frozen_reason = 'backlog_amortisation'
     ELSE:
       frozen_until_unix = NULL
     ```
   - Apply frozen status to all overdue cards atomically
   - Provide UI feedback: "X cards frozen until [date] to prevent burnout. Review [Y cards] today."
   - Allow force-review: User can override frozen status if they want to study frozen cards
   - Clear frozen_until when interval expires automatically

2. **Deck Import/Export Repository** (lib/data/repositories/import_export_repository_impl.dart)
   
   **Export Function:**
   - Serialize deck to JSON:
     ```json
     {
       "format_version": "1.0",
       "deck_name": "Surah Al-Baqarah",
       "deck_description": "Memorization practice",
       "card_count": 50,
       "created_at": "2026-08-13T10:30:00Z",
       "cards": [
         {
           "front_text": "الحمد لله رب العالمين",
           "back_text": "Praise be to Allah, Lord of the worlds",
           "qari_id": "qari-001",
           "harakat_preserved": true
         },
         ...
       ]
     }
     ```
   - Support both JSON and CSV formats (CSV: tab-separated, header: front\tback\n)
   - File picker for export destination
   - Validate JSON before writing to disk
   - Compressed export (.zip with manifest) deferred to V1.1

   **Import Function:**
   - File picker for import source (JSON or CSV)
   - Validate JSON schema before import
   - Detect conflicts: ask user to merge/skip/overwrite existing deck
   - Upsert cards: match by content hash, avoid duplicates
   - Preserve harakat if present in JSON
   - Return ImportValidationResult (success count, error count, warnings)

3. **Import/Export UI** (lib/presentation/screens/import_export_screen.dart)
   - Accessible from settings → Export/Import buttons
   - Export flow: Select deck → Select format (JSON/CSV) → Choose save location → Confirm
   - Import flow: Select file → Preview (deck name, card count) → Select merge strategy → Confirm → Show results
   - Progress bar for large imports (>1000 cards)
   - Success message: "Imported 50 cards. 0 duplicates skipped. 0 errors."
   - Error dialog with detailed messages (file corrupted, schema mismatch, etc.)

4. **Unit & Integration Tests**
   - Test JSON export/import roundtrip (50 cards) → verify data integrity
   - Test CSV export/import (ensure tab-separated parsing correct)
   - Test conflict resolution: merge/skip/overwrite strategies
   - Test error handling: invalid JSON, missing required fields, corrupted file
   - Test large dataset: 1000+ cards, export <5s, import <10s on T1
   - 15+ test cases, all passing

**Deliverables:**
- [ ] `lib/domain/usecases/amortisation_usecase.dart` (finalized)
- [ ] `lib/data/repositories/import_export_repository_impl.dart` (JSON + CSV)
- [ ] `lib/presentation/screens/import_export_screen.dart` (UI + logic)
- [ ] `test/unit/amortisation_usecase_test.dart` (amortisation logic)
- [ ] `test/unit/import_export_repository_test.dart` (JSON/CSV round-trip)
- [ ] `test/integration/import_export_integration_test.dart` (end-to-end)

**Success Metrics (Day 10 EOD):**
- Amortisation logic calculates frozen_until correctly
- JSON export/import preserves 100% deck integrity
- CSV import/export works (fallback format)
- Conflict resolution UI functional
- Import/export tests: 15/15 passing

---

### WEEK 6: ONBOARDING, FIRST-RUN EXPERIENCE & PHASE GATE (Days 11-15)

#### Day 11-12: Onboarding Screens & First-Run Flow

**Daily Goal:** Implement splash, welcome, and 3-slide tutorial; integrate into app startup.

**Tasks:**

1. **Splash Screen** (lib/presentation/screens/splash_screen.dart)
   - Display on app startup for 2-3 seconds
   - Show Q-Flow logo, app name, tagline
   - During this time: Initialize database, detect device tier, load default user
   - On first run: Transition to welcome screen after splash
   - On subsequent runs: Transition to main screen (home) after splash
   - Dark mode aware: Show appropriate background/text color

2. **Welcome Screen** (lib/presentation/screens/welcome_screen.dart)
   - Header: "Welcome to Q-Flow"
   - Body: 1-2 sentences explaining app purpose ("Smart spaced repetition for Quran memorization")
   - Call-to-action button: [Start Learning] → Opens language selection modal
   - Optional: Show 2-3 feature icons (📱 Offline, 🎵 Audio, 📊 Analytics)

3. **Language Selection Modal** (Modal-G, first-run context)
   - Same as settings modal, but presented first
   - On select: Save to settings, proceed to tutorial

4. **Tutorial Slides (3 slides)** (lib/presentation/screens/tutorial_screens.dart)
   
   **Slide 1: Create Your First Deck**
   - Icon: 📚 Book
   - Text: "Create decks for any subject you want to memorize. Quran, vocabulary, anything!"
   - Example: Show mini mockup of deck creation flow
   - Next button: [→ Continue]
   
   **Slide 2: Study with Smart Scheduling**
   - Icon: 🧠 Brain
   - Text: "Q-Flow uses FSRS algorithm to show cards at the perfect time to maximize memory retention."
   - Example: Show review screen with score buttons (0-5)
   - Next button: [→ Continue]
   
   **Slide 3: Audio & Synchronization**
   - Icon: 🎵 Audio
   - Text: "Listen to Qari recitations and record yourself. Q-Flow syncs your audio with the text automatically."
   - Example: Show waveform visualization
   - Final button: [✓ Get Started]

5. **First-Run Setup**
   - Create default user (id = 'default-user', name = 'Pengguna Q-Flow')
   - Load settings defaults (language, theme, audio settings)
   - Create sample deck (Vocabulary / "تعريف") with 5 cards:
     ```
     Front: الحمد لله | Back: Praise be to Allah, Lord of the worlds
     Front: الرحمن | Back: The Most Merciful
     Front: الملك | Back: The Sovereign
     Front: العليم | Back: The All-Knowing
     Front: الحكيم | Back: The All-Wise
     ```
   - Mark first-run as complete in settings (flag: first_run_completed = true)
   - Transition to main screen after tutorial

6. **Skip & Accessibility**
   - All tutorial screens can be skipped: [Skip] button on each slide → Jump to main
   - Tutorial accessible from Help menu in settings (reopenable)
   - Screen reader support for accessibility

**Deliverables:**
- [ ] `lib/presentation/screens/splash_screen.dart`
- [ ] `lib/presentation/screens/welcome_screen.dart`
- [ ] `lib/presentation/screens/tutorial_screens.dart` (3 slides)
- [ ] Updated `lib/main.dart` (navigation: splash → welcome/language → tutorial → main)
- [ ] `test/widget/onboarding_screens_test.dart` (skip, flow, data validation)

**Success Metrics (Day 12 EOD):**
- Splash screen displays for 2-3s then transitions correctly
- Welcome screen renders, language modal launches
- All 3 tutorial slides render without crashes
- Sample deck created with 5 cards
- Skip button works on all slides
- First-run flag set, subsequent restarts go directly to main screen

---

#### Day 13: Integration & Phase Exit Criteria

**Daily Goal:** Integrate all Phase 4 features, run comprehensive tests, validate phase completion.

**Tasks:**

1. **Feature Integration Testing**
   - Launch app on T1 device: Does splash → welcome → language → tutorial flow work?
   - Launch app on T3 device: Same flow, verify performance <300ms per screen
   - Statistics dashboard: Query performance test on 500-card dataset
   - Settings persistence: Change language → kill app → restart → verify language persists
   - Theme switching: Change theme in settings → verify all screens update immediately
   - Import/export: Export sample deck as JSON → import to new app instance → verify data integrity
   - Amortisation: Create 60 overdue cards → trigger amortisation → verify frozen_until applied → verify frozen cards excluded from today's due list

2. **Performance Profiling (Week 4 + Week 6 audit)**
   - Statistics query: Target <50ms T1, <100ms T3 → Measure with Android Profiler
   - Settings modal open/close: <100ms
   - Theme switch: <200ms (full UI repaint)
   - Language switch: <1s (string loading + UI rebuild)
   - Import 100 cards: <5s on T1, <10s on T3
   - Memory footprint with full Phase 4 features: Idle <150MB T3, Peak <220MB during import

3. **Code Coverage Audit**
   - Run coverage.py on lib/ → Target ≥80% for Phase 4 code
   - Critical paths: statistics_repository, settings_repository, import_export_repository, amortisation_usecase
   - Cover both success and error cases
   - Generate coverage report: `flutter test --coverage`

4. **Device Matrix Validation**
   - T1 (Flagship): All Phase 4 features 60 FPS, <50ms queries
   - T2 (Mid-range): All Phase 4 features 60 FPS, <75ms queries
   - T3 (Budget): All Phase 4 features 30 FPS minimum, <100ms queries
   - Test on: Redmi 9 (T3), mid-range device (T2), flagship (T1 if available)

5. **UI/UX Polish**
   - Check all modals for consistency: title, button placement, spacing
   - Verify dark mode support on all screens
   - Test accessibility: tab order, screen reader labels
   - Ensure no hardcoded strings (all i18n)
   - Verify loading spinners and error messages display correctly

**Deliverables:**
- [ ] Integration test results (pass/fail per feature)
- [ ] Performance profiling report (query latencies, memory, CPU)
- [ ] Code coverage report (≥80% target)
- [ ] Device matrix test results (T1/T2/T3)
- [ ] Bug log (issues found + resolution status)

**Success Metrics (Day 13 EOD):**
- All Phase 4 features integrated and working together
- Statistics queries <100ms on T3
- Settings persist across restarts
- Theme/language changes apply immediately
- Import/export roundtrip 100% data integrity
- Amortisation correctly frozen_until >50 cards
- Code coverage ≥80%
- No critical bugs; all P0 issues resolved

---

#### Day 14-15: Phase Exit Criteria Checklist & Documentation

**Daily Goal:** Validate all Phase 4 requirements met, document sign-off, prepare for Phase 5.

**Tasks:**

1. **Phase 4 Exit Criteria Checklist** (from BLUEPRINT_ROADMAP & ALASAN_FILE_ROADMAP_DIPECAH)
   
   ```
   FEATURE IMPLEMENTATION
   - [ ] F009: Statistics dashboard fully functional (5 metrics, 3 visualizations)
   - [ ] F014: Settings & preferences screen complete (8 setting options, all modals)
   - [ ] F012: Deck import/export working (JSON + CSV, roundtrip verified)
   - [ ] F015: Onboarding flow complete (splash, welcome, 3 slides, language selection)
   - [ ] F008: Backlog amortisation finalized (frozen_until logic tested)
   
   PERFORMANCE & QUALITY
   - [ ] Statistics queries: <50ms T1, <100ms T3 (measured on Redmi 9)
   - [ ] Theme/language changes: <200ms / <1s (no restart required)
   - [ ] Import/export roundtrip: 100% data integrity (card count, harakat preserved)
   - [ ] First-run flow: Creates default user, sample deck, settings
   - [ ] Code coverage: ≥80% for Phase 4 code (statistics, settings, import/export)
   
   PERSISTENCE & STATE
   - [ ] Settings persist across app kills and restarts
   - [ ] Theme/language changes apply immediately to all screens
   - [ ] First-run flag prevents re-running tutorial on subsequent launches
   - [ ] Frozen cards correctly excluded from daily due list
   - [ ] Sample deck created with 5 cards on first run
   
   TESTING
   - [ ] All Phase 4 unit tests passing (25+ test cases)
   - [ ] All Phase 4 integration tests passing (10+ scenarios)
   - [ ] Device matrix tests: T1/T2/T3 all functional
   - [ ] No crashes on empty dataset (new install)
   - [ ] No crashes on large dataset (2000+ cards)
   
   DOCUMENTATION
   - [ ] Phase 4 roadmap updated with actual vs. planned outcomes
   - [ ] All new files documented in code comments
   - [ ] Database schema validated (settings, statistics tables)
   - [ ] API contracts fulfilled (all DTOs correctly serialized)
   - [ ] Known issues logged (if any deferred to Phase 5 or V1.1)
   ```

2. **Sign-Off Documentation** (lib/PHASE_4_SIGNOFF.md)
   - Document what was completed
   - Document what was deferred (e.g., FSRS settings modal → V1.1)
   - Document any bugs or technical debt
   - Document performance baselines achieved
   - List blockers or concerns for Phase 5

3. **Transition to Phase 5**
   - Verify Phase 1-4 all complete and working
   - Backup database schema (snapshot for reference)
   - Prepare test plan for Phase 5 (from STP v1.0)
   - Review Phase 5 scope (Testing & Device Matrix)

**Deliverables:**
- [ ] Phase 4 exit criteria checklist (✓ all items marked)
- [ ] Phase 4 sign-off document
- [ ] Performance baseline report
- [ ] Bug log (P0/P1/P2 prioritized)
- [ ] Transition notes for Phase 5

**Success Metrics (Day 15 EOD):**
- 95%+ of phase 4 exit criteria checklist marked complete
- All P0 bugs resolved
- P1 bugs either resolved or documented for Phase 5
- Performance targets met (queries <100ms T3, memory <220MB)
- Code coverage ≥80%
- All features integrated and tested
- **Phase 4 APPROVED for sign-off**

---

## 🔍 FEATURE DEEP DIVE

### F009: Statistics Dashboard

**Description (from PRD v1.6):**
Provide users with visual feedback on their learning progress through retention metrics, ease factor breakdown, and daily streak tracking.

**Motivation:**
- Users need clarity on learning effectiveness (retention rate shows if spaced repetition is working)
- Motivation boost: Streak counter and stats dashboard keep users engaged
- Data-driven decisions: Users can adjust FSRS settings based on retention performance

**Database Schema References:**
- `statistics` table: Stores daily aggregated metrics (retention_rate, ease_factor, study_minutes, streak)
- `reviews` table: Source data for aggregations (review_score, reviewed_at_unix, review_duration)
- Indexes: idx_reviews_user_id, idx_statistics_user_id

**Logic Flow References (LOGIC_FLOW v1.0):**
- Aggregation logic: Retention rate = (reviews with q >= 3) / total_reviews × 100
- Streak calculation: Consecutive days with ≥1 review (check statistics table for gaps)
- Ease factor distribution: Bucket cards by q value

**UI Wireframe References (HALAMAN.md):**
- [09] Settings Screen (stats tab mentioned)
- Stats dashboard shows: retention line chart, ease histogram, streak badge

**Repository Interface (API_CONTRACT v1.0):**
```dart
abstract class StatisticsRepository {
  Future<Statistics?> getStatistics();
  Future<List<DailyRetention>> getRetentionTrend(int days);
  Future<EaseFactorBreakdown> getEaseFactorDistribution();
  Future<int> getCurrentStreak();
  Future<DueCardsForecast> getDueCardsForecast();
}

class Statistics {
  final double retentionRate;
  final EaseFactorBreakdown easeBreakdown;
  final int dailyStreak;
  final int longestStreak;
  final double avgReviewTime;
  final DateTime lastReviewAt;
}
```

**Unit Test Cases:**
1. Retention rate calculation: 10 passing (q≥3) + 5 failing (q<3) = 66.7%
2. Retention rate edge case: 0 reviews → return 0%
3. Ease factor distribution: Bucket correctly (easy=5,4; normal=3; hard=0,1,2)
4. Ease factor edge case: No cards → return empty distribution
5. Daily streak: Consecutive days [d1, d2, d3] → streak=3
6. Streak with gap: [d1, d2, d4, d5] → streak=2 (only latest)
7. Streak edge case: 0 reviews → streak=0
8. Due cards forecast: 10 due today, 15 due 7d, 20 due 14d, 30 due 30d
9. Chart data formatting: RetentionTrend returns last 30 days sorted ASC
10. Large dataset: 2000+ cards + 5000+ reviews → query <100ms T3

**Acceptance Criteria:**
- ✅ Statistics dashboard renders without crashes
- ✅ Retention rate, ease factor, streak, forecast all calculated correctly
- ✅ Charts render with correct data points
- ✅ Query performance: <50ms T1, <100ms T3
- ✅ Theme-aware colors (light/dark mode)
- ✅ Empty dataset handled gracefully (no errors, sensible defaults)

---

### F014: Settings & Preferences

**Description (from PRD v1.6):**
Allow users to customize language, theme, FSRS parameters, and audio settings with persistent storage.

**Motivation:**
- Localization: Users can switch between Indonesian, English, Arabic
- Personalization: Light/dark theme choice improves usability
- FSRS tuning: Advanced users can adjust retention target and max stability
- Audio control: Users manage autoplay, recording bitrate, waveform display

**Database Schema References:**
- `settings` table: Stores 8 preference options (language_code, theme_mode, fsrs_*, audio_*)
- Each user has exactly 1 settings row (UNIQUE constraint on user_id)
- Soft-delete support (is_deleted column for V1.1 sync)

**Logic Flow References (LOGIC_FLOW v1.0):**
- Settings validation: Language ∈ {id, en, ar}, theme ∈ {light, dark, system}
- FSRS parameters: retention 0.6-0.99, max_stability 10-50 days
- Audio: bitrate ∈ {32, 64, 96, 128}, boolean toggles for autoplay/waveform

**UI Wireframe References (HALAMAN.md):**
- [09] Settings Screen: Main settings list
- Modal-G: Language selection (id, en, ar)
- Modal-H: Theme selection (light, dark, auto)
- Modal-I: FSRS settings (V1.1+, placeholder)
- Modal-J: Audio settings (bitrate, toggles)

**Repository Interface (API_CONTRACT v1.0):**
```dart
abstract class SettingsRepository {
  Future<Settings?> getSettings();
  Future<void> updateSetting(String key, dynamic value);
  Future<void> resetSettings();
  Future<String> getLanguage();
  Future<void> setLanguage(String langCode);
}

class Settings {
  final String languageCode;    // id, en, ar
  final String themeMode;       // light, dark, system
  final double fsrsTargetRetention;
  final double fsrsMaxStability;
  final bool audioAutoplay;
  final int audioRecordingBitrate;
  final bool audioWaveformDisplay;
}
```

**Unit Test Cases:**
1. Get settings: Query database → return Settings DTO
2. Set language: Update settings, persist → verify getSetting returns new value
3. Set theme: Update settings, trigger provider → all listeners notified
4. Validate language: Accept id/en/ar, reject others
5. Validate bitrate: Accept 32/64/96/128, reject others
6. Validate retention: Accept 0.6-0.99, reject <0.6 or >0.99
7. Reset settings: Clear all preferences → load defaults
8. Persistence: Kill app, restart → verify settings retained
9. Concurrent access: Multiple threads read/write settings → no race conditions
10. Empty dataset: No settings row → return defaults

**Acceptance Criteria:**
- ✅ All 8 settings stored and retrieved correctly
- ✅ Settings validation prevents invalid values
- ✅ Changes persist across app restarts
- ✅ Theme change applies to all screens immediately
- ✅ Language change updates all UI text within <1s
- ✅ Provider notifies all listeners on setting change
- ✅ No crashes with concurrent read/write

---

### F012: Deck Import/Export

**Description (from PRD v1.6):**
Enable users to export decks to JSON/CSV format and import decks from files, supporting deck sharing and backup.

**Motivation:**
- Portability: Users can move decks between devices or apps
- Backup: Manual export provides data safety (supplement for V1.1 cloud sync)
- Sharing: Teachers can export deck templates for students
- Migration: Users from other apps (Anki, Quizlet) can import decks

**Database Schema References:**
- `decks` table: Deck metadata (id, name, description, created_at)
- `cards` table: Card content (front_text, back_text, qari_id, harakat_preserved)
- Export serializes decks + cards as JSON
- Import deserializes JSON and upserts to database

**Logic Flow References (LOGIC_FLOW v1.0):**
- JSON schema: `{ format_version, deck_name, cards: [{front, back, qari_id, harakat_preserved}] }`
- CSV schema: `front\tback\n` (tab-separated, no headers)
- Conflict resolution: Import can merge, skip, or overwrite existing deck
- Data integrity: Roundtrip JSON → import → export should yield identical deck

**UI Wireframe References (HALAMAN.md):**
- [10] Import/Export Screen: File picker, conflict dialog, progress bar
- File picker: Standard Android/iOS file browser
- Conflict dialog: Choose merge/skip/overwrite

**Repository Interface (API_CONTRACT v1.0):**
```dart
abstract class ImportExportRepository {
  Future<String> exportDeckToJson(String deckId);
  Future<String> exportDeckToCsv(String deckId);
  Future<ImportValidationResult> importDeckFromJson(String jsonString);
  Future<ImportValidationResult> importDeckFromCsv(String csvString);
}

class ImportValidationResult {
  final int successCount;
  final int skipCount;
  final int errorCount;
  final List<String> errors;
}
```

**Unit Test Cases:**
1. Export JSON: Create deck with 10 cards → export → verify JSON schema
2. Import JSON: Valid JSON → import → verify 10 cards inserted
3. Roundtrip: Export → import → export → verify identical (JSON equality)
4. CSV export: Create deck → export CSV → verify tab-separated format
5. CSV import: Valid CSV → import → verify cards inserted
6. Conflict merge: Import existing deck name → merge strategy → verify no duplicates
7. Conflict skip: Import existing → skip strategy → verify no changes
8. Conflict overwrite: Import existing → overwrite → verify old cards replaced
9. Error handling: Malformed JSON → return ImportValidationResult with errors
10. Large dataset: 1000+ cards → export <5s, import <10s, verify integrity

**Acceptance Criteria:**
- ✅ JSON export/import preserves 100% deck data
- ✅ CSV export/import works as fallback format
- ✅ Conflict resolution UI functional
- ✅ Roundtrip test passes (export → import → export = identical)
- ✅ Import performance: 100 cards <2s on T1, <5s on T3
- ✅ Error messages clear (corrupted file, schema mismatch, etc.)
- ✅ No data loss during import

---

### F015: Onboarding & Tutorial

**Description (from PRD v1.6):**
Guide new users through app setup with splash screen, welcome message, language selection, and 3-slide interactive tutorial.

**Motivation:**
- Reduce learning curve: Tutorial explains core concepts (decks, review workflow, audio)
- Increase retention: Users who complete tutorial are more likely to stay
- Personalization: Language selection before tutorial (i18n from the start)
- First-run experience: Create sample deck so users can immediately start studying

**Database Schema References:**
- `settings` table: first_run_completed flag (boolean)
- `decks` table: Sample deck created with 5 Quranic vocabulary cards
- `users` table: Default user created on first run

**Logic Flow References (LOGIC_FLOW v1.0):**
- First-run detection: Check settings.first_run_completed
- Sample deck: "Vocabulary" / "تعريف" with 5 cards (Quranic terms)
- Default settings: Language=user selected, Theme=system, Audio autoplay=true

**UI Wireframe References (HALAMAN.md):**
- [01] Splash Screen: Logo, tagline, database init progress
- [02] Welcome Screen: Brief intro, language selection button
- [03] Tutorial Slide 1: Deck creation explanation
- [04] Tutorial Slide 2: Review workflow explanation
- [05] Tutorial Slide 3: Audio & sync explanation

**Repository Interface (API_CONTRACT v1.0):**
```dart
class FirstRunResult {
  final bool isFirstRun;
  final String defaultLanguage;
  final bool sampleDeckCreated;
}

// Usecase (domain layer)
Future<FirstRunResult> executeFirstRun(String selectedLanguage);
```

**Unit Test Cases:**
1. First-run detection: App launch → isFirstRun=true → show splash+welcome
2. Second-run detection: Complete tutorial → isFirstRun=false → show splash → main
3. Language selection: Select Indonesian → settings.language_code='id' → tutorial in Indonesian
4. Sample deck creation: First run → verify 5 cards in "Vocabulary" deck
5. Default settings: First run → verify language, theme, audio defaults
6. Skip tutorial: Click [Skip] on each slide → jump to main
7. Complete tutorial: Click [Get Started] on final slide → navigate to main
8. Reopen tutorial: In settings → help → Tutorial → show slides again
9. Theme on tutorial: Dark mode → tutorial slides dark themed
10. Empty deck: After tutorial, "Vocabulary" deck should be visible in deck list

**Acceptance Criteria:**
- ✅ Splash screen displays for 2-3s
- ✅ Welcome screen functional (language selection launches)
- ✅ All 3 tutorial slides render without crashes
- ✅ Sample deck created with 5 cards on first run
- ✅ Skip button works on all slides
- ✅ Tutorial skippable and reopenable
- ✅ Theme-aware (light/dark mode support)
- ✅ No crashes with empty dataset

---

### F008: Backlog Amortisation (Finalization)

**Description (from PRD v1.6):**
Implement intelligent backlog recovery that freezes excessive overdue cards, preventing burnout while maintaining learning momentum.

**Motivation:**
- User burnout: >50 overdue cards → harsh daily targets → users quit
- Sustainable recovery: Frozen cards gradually thawed over time (not all-or-nothing)
- Flexibility: Users can force-review frozen cards if they choose
- Transparency: Clear UI messaging about why cards are frozen

**Database Schema References:**
- `cards` table: frozen_until_unix (timestamp when amortisation expires)
- Frozen cards: filtered out from daily due cards query
- Clear frozen_until: When frozen_interval expires OR user force-reviews

**Logic Flow References (LOGIC_FLOW v1.0):**
```
IF overdue_cards > 50:
  frozen_interval_days = overdue_cards / 20
  frozen_until_unix = now_unix + (frozen_interval_days * 86400)
  SET frozen_reason = 'backlog_amortisation'
ELSE:
  No amortisation applied
```

**UI Wireframe References (HALAMAN.md):**
- Home screen: Show message "X cards frozen until [date]" if amortisation active
- Review screen: Show badge if card is frozen (user can force-review)

**Repository Interface (API_CONTRACT v1.0):**
```dart
class AmortisationResult {
  final int totalOverdueCards;
  final int frozenCards;
  final DateTime frozenUntil;
  final int daysToThaw;
}

Future<AmortisationResult> applyAmortisation();
Future<void> forceReviewFrozenCard(String cardId);
```

**Unit Test Cases:**
1. No amortisation: 30 overdue cards → frozen_until_unix = NULL
2. Amortisation threshold: 50 overdue cards → apply amortisation
3. Frozen interval calculation: 100 overdue cards → frozen_interval_days = 5 → verify unix timestamp
4. Frozen cards excluded: 60 overdue (50 frozen, 10 not) → due list contains only 10
5. Frozen expires: Amortise today → frozen_until = now + 5 days → after 5 days, cards unfrozen
6. Force review: Card frozen → user clicks force-review → card becomes reviewable
7. Amortisation updates UI: Apply amortisation → home screen shows message
8. Concurrent amortisation: Run twice → second run updates frozen_until atomically
9. Large dataset: 5000 overdue cards → amortise <5s on T1, <15s on T3
10. Recovery feedback: Message shows "X cards frozen until [readable date]"

**Acceptance Criteria:**
- ✅ Amortisation applies frozen_until only when overdue > 50
- ✅ Frozen interval calculation mathematically correct
- ✅ Frozen cards excluded from daily due list
- ✅ Force-review allows user to override frozen status
- ✅ UI clearly communicates amortisation status
- ✅ Frozen_until expires automatically after interval
- ✅ No harsh penalties, user stays engaged

---

## 🚨 RISK MITIGATION

| Risk | Likelihood | Impact | Mitigation | Owner | Check-in |
|------|------------|--------|-----------|-------|----------|
| Statistics queries timeout on large dataset (2000+ cards) | Medium | High | Pre-compute aggregations daily, cache results, add indexes, benchmark on T3 | Aulia | Day 2 EOD |
| Settings changes don't persist | Low | High | Write settings table atomically, validate on app load, test kill/restart cycles | Aulia | Day 7 EOD |
| Theme change doesn't apply to all screens | Medium | Medium | Use Provider to notify all listeners on theme change, test on all screens | Aulia | Day 8 EOD |
| Language switch doesn't update all text | Medium | Medium | Implement i18n framework early (easy_localization), test with 3 languages | Aulia | Day 8 EOD |
| JSON import corrupts deck data | Low | High | Validate JSON schema before import, test roundtrip on 50+ card decks, preserve harakat | Aulia | Day 10 EOD |
| Amortisation frozen_interval too harsh | Medium | Medium | User feedback during beta, adjust multiplier if needed, allow force-review override | Aulia | Day 10 EOD |
| Onboarding tutorial skipped by all users | Low | Medium | Make tutorial optional but incentivize (help menu, first-time tips), collect metrics in beta | Aulia | Day 12 EOD |
| First-run sample deck not created | Low | Medium | Add unit test to verify sample deck creation, log errors if CRUD fails | Aulia | Day 12 EOD |
| Performance regresses after Phase 4 features | Medium | High | Run performance profiling at day 13, compare against Phase 3 baseline, fix before gate | Aulia | Day 13 EOD |
| Phase 4 exit criteria not met by day 15 | Low | High | Track progress daily, identify blockers early, cut nice-to-have features if needed | Aulia | Day 15 EOD |

---

## 🧪 TESTING STRATEGY

### Unit Testing (Days 1-10)

**Statistics Repository (15 test cases)**
- Retention rate calculation (3 cases)
- Ease factor distribution (3 cases)
- Daily streak logic (3 cases)
- Due cards forecast (3 cases)
- Edge cases (empty dataset, nulls) (3 cases)

**Settings Repository (10 test cases)**
- Get/set all 8 settings (8 cases)
- Validation of language/theme/bitrate/retention (2 cases)

**Import/Export Repository (15 test cases)**
- JSON export/import (5 cases)
- CSV export/import (5 cases)
- Conflict resolution (3 cases)
- Error handling (2 cases)

**Amortisation Usecase (10 test cases)**
- Frozen interval calculation (3 cases)
- Frozen cards exclusion (3 cases)
- Force-review override (2 cases)
- Edge cases (2 cases)

**Target Coverage:** ≥80% for critical paths

### Integration Testing (Days 6-13)

**Settings Persistence** (3 cases)
- Save setting → kill app → restart → verify retained
- Language change → verify i18n updates all screens
- Theme change → verify all screens update immediately

**Import/Export Roundtrip** (3 cases)
- Export 50 cards as JSON → import → verify identical
- Export 20 cards as CSV → import → verify count and content
- Conflict resolution: Import existing deck with merge/skip/overwrite

**Amortisation Integration** (3 cases)
- Create 60 overdue cards → apply amortisation → verify due list updated
- Force-review frozen card → verify card becomes available
- Amortisation expires → verify frozen cards automatically unfrozen

**First-Run Flow** (3 cases)
- First launch: Splash → welcome → language → tutorial → main
- Second launch: Splash → main (no tutorial)
- Sample deck: Verify 5 cards created and accessible

### Device Matrix Testing (Days 6-13)

**T1 (Flagship: Snapdragon 870+, 8GB RAM)**
- Statistics dashboard <50ms, 60 FPS
- All features render smoothly
- Import 500 cards <3s

**T2 (Mid-range: Snapdragon 680-750, 4-6GB RAM)**
- Statistics dashboard <75ms, 60 FPS
- All features render smoothly
- Import 500 cards <5s

**T3 (Budget: MediaTek Helio G80, 2-4GB RAM)**
- Statistics dashboard <100ms, 30 FPS minimum
- All features render (may have slight jank)
- Import 500 cards <10s
- Memory peak <220MB during heavy operations

### Performance Profiling (Day 6, Day 13)

**Metrics to Measure:**
- Query latencies (statistics, settings read/write)
- Theme/language switch latency
- Import/export duration
- Memory peak during operations
- FPS during scrolling (stats chart)
- CPU usage during active session

**Tools:**
- Android Profiler (CPU, Memory, FPS)
- SQLite query analyzer (EXPLAIN QUERY PLAN)
- Flutter DevTools (frame metrics)

---

## 📊 CODE METRICS

### Coverage Target
- **Critical paths:** ≥80% (statistics, settings, import/export, amortisation)
- **UI widgets:** ≥60% (screens, modals, navigation)
- **Overall Phase 4:** ≥75%

### Performance SLA
| Metric | T1 | T2 | T3 | Target |
|--------|----|----|----|----|
| Statistics query latency | <50ms | <75ms | <100ms | ✅ |
| Theme switch latency | <100ms | <150ms | <200ms | ✅ |
| Language switch latency | <500ms | <750ms | <1s | ✅ |
| Import 100 cards | <2s | <3s | <5s | ✅ |
| Export 100 cards | <1s | <1.5s | <2s | ✅ |
| Memory idle | <140MB | <160MB | <180MB | ✅ |
| Memory peak (import) | <200MB | <210MB | <220MB | ✅ |

### Regression Prevention
- All Phase 1-3 tests must still pass (no regressions)
- Database schema backward compatible (migrations tested)
- No breaking changes to API contracts

---

## 📋 PHASE EXIT CRITERIA (Checklist)

```
FEATURE IMPLEMENTATION
- [ ] F009: Statistics dashboard fully implemented (5 metrics, 3 charts)
  - [ ] Retention rate calculated correctly
  - [ ] Ease factor distribution histogram
  - [ ] Daily streak tracker
  - [ ] Due cards forecast
  - [ ] Study minutes trend
  
- [ ] F014: Settings & preferences complete
  - [ ] Language selection modal (id, en, ar)
  - [ ] Theme selection modal (light, dark, auto)
  - [ ] FSRS settings modal (placeholder for V1.1)
  - [ ] Audio settings modal (bitrate, toggles)
  - [ ] All settings persist across restarts
  
- [ ] F012: Deck import/export working
  - [ ] JSON export/import functional
  - [ ] CSV export/import functional
  - [ ] Conflict resolution (merge/skip/overwrite)
  - [ ] Roundtrip test passes (export→import→export = identical)
  
- [ ] F015: Onboarding flow complete
  - [ ] Splash screen (2-3s duration)
  - [ ] Welcome screen
  - [ ] Language selection (first-run context)
  - [ ] Tutorial slide 1 (deck creation)
  - [ ] Tutorial slide 2 (review workflow)
  - [ ] Tutorial slide 3 (audio & sync)
  - [ ] Sample deck created (5 cards)
  - [ ] Skip button functional
  - [ ] Tutorial reopenable from help menu
  
- [ ] F008: Backlog amortisation finalized
  - [ ] Frozen_until calculation correct
  - [ ] Frozen cards excluded from due list
  - [ ] Force-review override working
  - [ ] Amortisation message displayed to user

PERFORMANCE & QUALITY
- [ ] Statistics queries: <50ms T1, <100ms T3 (measured)
- [ ] Theme switch: <200ms (no restart)
- [ ] Language switch: <1s (all text updated)
- [ ] Import/export: <5s for 100 cards on T1, <10s on T3
- [ ] Memory peak during import: <220MB T3
- [ ] FPS during stats chart scrolling: ≥30 T3, ≥60 T1/T2
- [ ] Code coverage: ≥80% for Phase 4 critical paths

PERSISTENCE & STATE
- [ ] Settings persist across app kills and restarts
- [ ] Theme/language changes apply immediately
- [ ] First-run flag prevents re-running tutorial
- [ ] Frozen cards correctly excluded from daily due
- [ ] Sample deck persists after tutorial

TESTING
- [ ] All Phase 4 unit tests passing (50+ test cases)
- [ ] All Phase 4 integration tests passing (15+ scenarios)
- [ ] Device matrix tests (T1/T2/T3): All features working
- [ ] No crashes on empty dataset
- [ ] No crashes on large dataset (2000+ cards)
- [ ] No regressions in Phase 1-3 tests

DATABASE & API
- [ ] Settings table schema validated
- [ ] Statistics table queries verified
- [ ] All DTOs correctly serialized/deserialized
- [ ] Foreign keys maintained (cascade delete works)

DOCUMENTATION
- [ ] Phase 4 roadmap updated with actuals
- [ ] All new files documented (code comments)
- [ ] Database schema documented (settings, statistics)
- [ ] Known issues logged (P0/P1/P2 prioritized)
- [ ] Performance baseline captured
- [ ] Transition notes for Phase 5 prepared

UI/UX POLISH
- [ ] All modals styled consistently
- [ ] Dark mode support on all screens
- [ ] Accessibility (tab order, screen reader labels)
- [ ] No hardcoded strings (all i18n)
- [ ] Loading/error states display correctly
- [ ] No visual glitches on T3 budget devices

SIGN-OFF
- [ ] Phase 4 owner (Aulia) approves all exit criteria
- [ ] No critical bugs remaining
- [ ] P1 bugs either resolved or deferred with clear justification
- [ ] Ready for Phase 5 (Testing & Device Matrix)
```

---

## 🔗 TRANSITION TO PHASE 5

### Deliverables from Phase 4
- All Phase 4 features integrated and tested
- Performance baselines established (query times, memory, FPS)
- Database schema stable (no breaking changes planned for Phase 5)
- Code coverage ≥80% for critical paths
- All unit tests passing (50+ test cases)

### Preparation for Phase 5
1. Review STP v1.0 (System Test Plan) for testing requirements
2. Identify test devices: Redmi 9 (T3), mid-range Android (T2), flagship (T1)
3. Install test frameworks: flutter_test, mockito, integration_test
4. Set up CI/CD (optional): GitHub Actions for automated testing
5. Prepare DRP (Disaster Recovery Plan) scenarios for Phase 6

### Phase 5 Scope Preview
**Phase 5: Testing & Device Matrix (Weeks 6-7, overlaps with Phase 4)**
- Comprehensive unit testing (FSRS 15, NLP 25+, Phase 4 50+ test cases)
- Integration testing (CRUD, review workflow, audio, import/export)
- E2E testing (3 critical user journeys)
- Device matrix validation (T1/T2/T3 performance SLA)
- Performance profiling and optimization
- DRP scenario testing (12 disaster scenarios)

---

## 📞 QUICK REFERENCE

### Key Dates
- **Week 4 Gate:** Day 5 (Statistics + Settings skeleton)
- **Week 5 Gate:** Day 10 (Settings + Amortisation + Import/Export complete)
- **Week 6 Gate:** Day 15 (Onboarding + Phase 4 exit criteria all met)

### Daily Standup Template (Use Daily)
```
DATE: [YYYY-MM-DD]
YESTERDAY: [What was completed]
TODAY: [What will be done]
BLOCKERS: [Any issues or dependencies]
METRICS: [Progress toward day's goal]
```

### Important Files
- BLUEPRINT_ROADMAP.md – Master guide (phase 4 section: lines 294-340, 343-389)
- DATABASE_SCHEMA v1.0 – Tables: statistics, settings
- LOGIC_FLOW v1.0 – Amortisation algorithm, aggregations
- API_CONTRACT v1.0 – DTOs for Statistics, Settings, ImportExport
- HALAMAN.md – Wireframes: [09] Settings, modals G-J, onboarding slides
- STP v1.0 – Test cases and acceptance criteria

### Contact Points
- Blockers: Review BLUEPRINT_ROADMAP risk mitigation section
- Database questions: Check DATABASE_SCHEMA v1.0
- UI/UX questions: Reference HALAMAN.md
- Testing strategy: See STP v1.0

---

## 📝 SIGN-OFF

| Role | Name | Date | Approval |
|------|------|------|----------|
| Roadmap Owner | M. Arif Aulia | 2026-08-13 | ⏳ PENDING PHASE 4 COMPLETION |
| Phase 4 Implementation | M. Arif Aulia | TBD | ⏳ IN PROGRESS |
| Phase 4 Testing | M. Arif Aulia | TBD | ⏳ IN PROGRESS |
| Phase 4 Exit Gate | M. Arif Aulia | TBD | ⏳ PENDING |

---

**END OF ROADMAP PHASE 4 v1.0**

*Phase 4 transforms Q-Flow from a functional prototype into a polished, feature-complete application ready for beta testing. Focus on quality: accurate aggregations, persistent settings, reliable import/export, and delightful onboarding.*

*All success criteria defined. All risks mitigated. All files documented.*

*Now start Week 4. Trust your plan. Build Phase 4.*

---

**Document Accuracy:** ✅ 100% validated against BLUEPRINT_ROADMAP.md (Phases 4-5 section), DATABASE_SCHEMA v1.0 (statistics & settings tables), LOGIC_FLOW v1.0 (amortisation, aggregations), HALAMAN.md (wireframes 09, modals G-J, tutorials), API_CONTRACT v1.0 (Statistics, Settings, ImportExport DTOs), PRD v1.6 (F009, F012, F014, F015, F008), and STP v1.0 (test cases)

**Template Compliance:** ✅ Consistent with ROADMAP_FASE_1/2/3 structure (header, executive summary, week-by-week, feature deep dive, risk mitigation, testing strategy, exit criteria, sign-off)

**Phase Alignment:** ✅ Covers Weeks 4-6 from BLUEPRINT_ROADMAP, features F009/F012/F014/F015/F008, unlocks Phase 5 (Testing & Device Matrix)

**Status:** ✅ READY FOR IMPLEMENTATION

**Created by:** M. Arif Aulia  
**Date:** 2026-08-13  
**Version:** 1.0 (Final)
