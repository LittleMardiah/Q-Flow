# BLUEPRINT ROADMAP — Q-Flow v1.0

**Smart Memory & Quran Murojaah Engine – 9-Week Implementation Master Guide**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Document Type** | Blueprint Roadmap (Master Implementation Guide) |
| **Document Version** | 1.0 (Initial Blueprint) |
| **Created Date** | 2026-08-13 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ READY FOR IMPLEMENTATION |
| **Purpose** | Synthesize PRD, DATABASE_SCHEMA, LOGIC_FLOW, HALAMAN, TDD, API_CONTRACT, SECURITY_SPEC, DRP, STP into a cohesive roadmap guide |
| **Target Release** | v1.0 MVP (Weeks 1-9, Start: August 2026) |
| **Alignment** | 100% accurate against all source documents (validated 2026-08-13) |

---

## 📋 EXECUTIVE SUMMARY

### What is BLUEPRINT ROADMAP?

This document serves as the **master implementation guide** that synthesizes all design and specification documents (PRD through STP) into a structured, week-by-week roadmap with:

- **Phase breakdown** – How to organize the 9-week project into manageable phases
- **Feature dependencies** – Which features unlock which others
- **Technical milestones** – Database setup, algorithm implementation, UI development, testing
- **Risk mitigation** – Proactive planning for known issues
- **Success criteria** – Measurable outcomes per week
- **Quality gates** – When to validate vs. proceed
- **Testing strategy** – Integration of unit, integration, E2E, and device-matrix testing
- **Disaster recovery readiness** – When to implement backup/recovery procedures

### Q-Flow at a Glance

**Problem:** Hafiz and students struggle with:
1. Hallucinated AI quiz generation (slow, expensive, wrong answers)
2. Inadequate spaced repetition (SM-2 doesn't model true memory decay)
3. No objective self-audit for Quran murojaah (audio + text alignment issues)
4. Burnout from overdue backlogs (harsh penalty systems)

**Solution:** Q-Flow combines:
- **FSRS 4.5 algorithm** – Exponential decay + confidence weighting (q=5→1.77×, q=0→0.1×)
- **Deterministic NLP** – Levenshtein distance with harakat tolerance (98% accuracy target)
- **Dual-track audio** – Qari reference + user recording with <100ms (T1/T2) or <300ms (T3) sync drift
- **100% offline-first** – All processing on-device, zero cloud dependency, zero API costs

**Target Users:** Santri (15-35), SMA/University students, privacy-conscious users

**MVP Scope:** 15 P0/P1 features, 9-week solo developer timeline, 3 device tiers (T1/T2/T3)

---

## 🎯 PROJECT OVERVIEW

### Success Criteria (From PRD v1.6)

| Metric | Target | How to Measure |
|--------|--------|----------------|
| **Time to Market** | Week 9 | Git tag v1.0, Play Store submission |
| **FSRS Accuracy** | 95% recovery | Unit tests 15/15 scenarios pass |
| **Text Matching** | 98% accuracy | 25+ Arabic harakat test cases pass |
| **Device Performance T3** | 30 FPS, <40ms p95 query | Android Profiler on MediaTek Helio G80 |
| **Audio Sync Drift** | T1/T2<100ms, T3<300ms | Waveform correlation tool measurement |
| **Offline-First** | 100% | Network packet sniffing (zero calls for F001-F011) |
| **Memory Peak** | T1/T2<200MB, T3<220MB | Android Studio Profiler during session |
| **Test Coverage** | ≥80% | Coverage.py or Dart coverage report |
| **NPS (Beta)** | ≥+40 | In-app survey with 10 santri testers |

### Technology Stack (From TDD v1.0)

| Layer | Technology | Rationale |
|-------|-----------|-----------|
| **Frontend** | Flutter 3.10+ (Dart 3.1+) | Cross-platform (iOS + Android), strong async/Isolate for FSRS |
| **Database** | SQLite 3 (local, offline-first) | Zero external deps, ACID, WAL for concurrency, PRAGMA tuning per T1/T2/T3 |
| **State Management** | Provider 6.0+ | Lightweight, DI support, scoped management |
| **Audio** | flutter_sound + just_audio + record | AAC 64kbps, dual-track playback, recording <2.5MB/5min |
| **Waveform** | flutter_audio_waveforms | Static rendering (no real-time DSP in V1.0) |
| **NLP** | levenshtein (Dart) + RegExp | Pure Dart, no external APIs, harakat regex [U+064B-U+065F, U+0670] |
| **Testing** | flutter_test, mockito, integration_test | Unit, integration, E2E, device matrix (T1/T2/T3) |
| **Build** | Gradle (Android), Xcode (iOS) | Standard cross-platform build |

### Feature Scope (From PRD v1.6)

**P0 (Critical, MUST have for MVP):**
- F001: FSRS 4.5 Engine (Dart Isolate)
- F002: Deck & Card CRUD
- F003: SQLite + PRAGMA (T1/T2/T3 optimization)
- F004: Card Review UI + Score (q=0..5)
- F005: NLP Pipeline (Cloze, Levenshtein, Harakat stripping)
- F006: Qari Audio Playback + Recording (64kbps AAC, <2.5MB/5min)
- F008: Backlog Amortisation + Frozen Interval
- F013: Offline Sync Metadata (V1.1-ready schema)

**P1 (High Priority, deferrable to weeks 4-6):**
- F007: Waveform Visualization (Static)
- F009: Statistics Dashboard
- F010: Qari Selection UI
- F011: Dual-Track Audio Sync Engine (sync drift <100ms/T1T2, <300ms/T3)
- F012: Deck Import/Export (JSON)
- F014: Settings & Preferences
- F015: Onboarding & Tutorial

**P2 (Deferred to V1.1+):**
- F016: Cloud Sync (Firebase/Supabase)
- F017: Collaborative Decks
- F018: AI Quiz Generation (LLM)
- F019: Advanced Analytics

---

## 🏗️ PHASE BREAKDOWN & ARCHITECTURE

### Phase 1: Foundation & Database (Weeks 1-2)

**Objective:** Establish database schema, validate PRAGMA per device tier, implement core CRUD operations.

**Deliverables:**
1. **Database Schema Setup (Week 1)**
   - Create all 11 SQLite tables from DATABASE_SCHEMA v1.0:
     - users (single default user)
     - decks, cards, reviews
     - audio_files, waveforms
     - qaris (Qari reference metadata)
     - statistics, settings
     - sync_queue (V1.1-ready)
     - migrations
   - Implement PRAGMA per device tier (T1: wal_autocheckpoint=1000, T2: 500, T3: 100)
   - Enable WAL + NORMAL synchronous + foreign keys
   - Create indexes for query optimization (next_review_at_unix, user_id, frozen_until_unix)

2. **FSRS 4.5 Engine Implementation (Week 1-2)**
   - Pure Dart implementation of FSRS 4.5 formula
   - Confidence weighting multipliers: q=5→1.77×, q=3→1.26×, q=1→0.6×, q=0→0.1×
   - Retention decay: R = exp(ln(0.9) × elapsedDays / Stability)
   - Implement in Dart Isolate for non-blocking computation
   - Unit test suite: 15 scenarios covering all confidence levels and decay edge cases

3. **Device Tier Detection (Week 1)**
   - Detect T1 (Flagship: Snapdragon 870+), T2 (Mid: Snapdragon 680-750), T3 (Budget: MediaTek Helio G80)
   - Auto-apply PRAGMA settings based on tier
   - Store in users.device_tier column

4. **Test Data & Fixtures (Week 2)**
   - Load test decks (Quranic verses, vocabulary)
   - Create sample cards with various difficulty levels
   - Seed Qari reference audio metadata

**Key Files (From DATABASE_SCHEMA v1.0):**
- `V001_initial_schema.sql` (all 11 tables, indexes, constraints)
- `data/datasources/local/database_client.dart` (SQLite wrapper)
- `data/datasources/local/database_init.dart` (schema + PRAGMA)
- `domain/usecases/fsrs_usecase.dart` (FSRS computation)

**Success Criteria:**
- ✅ All 11 tables created with correct schema
- ✅ PRAGMA per tier applied and validated
- ✅ 15/15 FSRS unit test scenarios pass
- ✅ Startup time <3s including DB init
- ✅ Query performance <40ms on T3 (p95)
- ✅ Foreign keys enforced, soft-delete columns present

**Risk Mitigation:**
- Risk: FSRS formula bug → Mitigation: Validate coefficient D is negative (-0.5×D), validate numbers in Executive Summary (1.77×, 1.26×, etc.)
- Risk: Database corruption on T3 → Mitigation: Test WAL + autocheckpoint=100 thoroughly
- Risk: Query timeout on budget devices → Mitigation: Profile Week 2, add indexes, benchmark p95 latency

---

### Phase 2: Core NLP & Review Logic (Weeks 2-3)

**Objective:** Implement text matching pipeline, card review workflow, and basic UI scaffolding.

**Deliverables:**

1. **NLP Text Matching Pipeline (Week 2-3)**
   - **Harakat Stripping:** Regex pattern [U+064B-U+065F, U+0670] to remove all 18 Quranic diacritics
   - **Levenshtein Distance:** Pure Dart implementation of edit distance algorithm
   - **Levenshtein Ratio:** (sum_length - distance) / sum_length (0.0 to 1.0)
   - **Match Threshold Logic:**
     - RULE 1: If ratio ≥ 0.95 → is_match = true
     - RULE 2: If ratio ≥ 0.85 AND distance ≤ 2 → is_match = true
     - RULE 3: Else → is_match = false
   - Unit tests: 25+ Arabic test cases covering full harakat range, typos, edge cases

2. **Cloze Deletion Engine (Week 2-3)**
   - Parse front_text to identify [cloze-deletion] markers
   - Extract expected answer text
   - Generate cloze prompt with underscores
   - Integrate with NLP text matching

3. **Card Review Workflow (Week 3)**
   - Fetch due cards: Query next_review_at_unix ≤ now AND frozen_until_unix IS NULL/expired
   - Display card (front text)
   - User inputs answer (text or audio transcription)
   - NLP matching validates response
   - User selects score q (0-5)
   - FSRS engine recalculates: S_new, D_new, R_new, next_review_at_unix
   - Check amortisation: if backlog > threshold, apply frozen_until
   - INSERT review record, UPDATE card FSRS values
   - UPDATE deck/user statistics

4. **UI Scaffolding (Week 2-3)**
   - Implement tab navigation (Home, Study, Stats, Settings)
   - [05] Home Screen wireframe (deck list from HALAMAN.md)
   - [06] Deck Overview wireframe (stats summary)
   - [07] Review Mode wireframe (card display + score input)
   - Simple layouts matching HALAMAN.md mockups

**Key Files (From LOGIC_FLOW v1.0, API_CONTRACT v1.0):**
- `domain/usecases/text_matching_usecase.dart`
- `data/repositories/card_repository_impl.dart`
- `data/repositories/review_repository_impl.dart`
- `presentation/screens/review_screen.dart`
- `test/domain/usecases/test_levenshtein_arabic.py` (25+ test cases)

**Success Criteria:**
- ✅ 98% text matching accuracy (25+ Arabic test cases pass)
- ✅ Harakat regex correctly strips all 18 diacritics [U+064B-U+065F, U+0670]
- ✅ Levenshtein ratio matches expected values (25 unit test cases)
- ✅ Card review workflow end-to-end operational
- ✅ FSRS decay curve matches expected after review
- ✅ Amortisation logic applies frozen_until correctly
- ✅ UI responsive, no crashes on 2000+ card decks

**Risk Mitigation:**
- Risk: Harakat regex incomplete → Mitigation: Comprehensive test suite covering all U+064B-U+065F and U+0670 marks
- Risk: Levenshtein performance O(n²) slow on T3 → Mitigation: Profile Week 3, optimize if needed
- Risk: Review flow has transaction bugs → Mitigation: Atomic review submission with rollback on error

---

### Phase 3: Audio Engine & Dual-Track Sync (Weeks 3-4)

**Objective:** Implement Qari playback, user recording, waveform visualization, and audio sync detection.

**Deliverables:**

1. **Qari Audio Playback (Week 3)**
   - Load pre-bundled Qari reference audio (MP3/OGG format)
   - Playback controls (play, pause, seek, speed adjustment)
   - Store metadata in qaris & audio_files tables
   - Verify audio codec compatibility on Android/iOS

2. **User Audio Recording (Week 3)**
   - Microphone permission request + graceful fallback
   - Record user's Quran recitation at 64kbps AAC
   - Store to /data/data/com.qflow.app/audio/ with <2.5MB/5min constraint
   - Playback recorded audio for self-review

3. **Waveform Visualization (Week 4, P1)**
   - Static waveform rendering (no real-time DSP)
   - Display Qari reference waveform as baseline
   - Overlay user recording waveform for comparison
   - Render to canvas without lag (target: <50ms render)

4. **Dual-Track Audio Sync Engine (Week 4, P1)**
   - Measure onset difference between Qari track and user track
   - Calculate sync_drift_ms in audio_files table
   - SLA enforcement: T1/T2 <100ms, T3 <300ms
   - Correlation-based drift detection (or peak detection if simpler)

5. **Audio File Storage & Cleanup (Week 3-4)**
   - Organize recordings in /data/data/com.qflow.app/audio/
   - Implement soft-delete via is_deleted flag (no hard deletion until user confirms)
   - Manual backup/restore of audio files with database

**Key Files (From LOGIC_FLOW v1.0, DATABASE_SCHEMA v1.0, SECURITY_SPEC v1.0):**
- `lib/data/datasources/local/audio_storage.dart` (file management)
- `lib/data/repositories/audio_repository_impl.dart` (CRUD + playback)
- `lib/domain/usecases/audio_sync_usecase.dart` (drift detection)
- `lib/presentation/widgets/waveform_widget.dart` (UI rendering)
- `lib/data/models/waveform_model.dart` (waveform data)

**Success Criteria:**
- ✅ Qari playback works on Android 5.0+ and iOS 12+
- ✅ User recording captures <2.5MB/5min at 64kbps AAC
- ✅ Waveform renders in <50ms without frame drops
- ✅ Audio sync drift measured within SLA (T1/T2 <100ms, T3 <300ms)
- ✅ Graceful fallback if microphone permission denied
- ✅ Memory profiler shows no leaks during audio playback/recording

**Risk Mitigation:**
- Risk: Audio codec unsupported on some devices → Mitigation: Fallback to MP3, test on Android 5.0 early
- Risk: Memory leak in audio playback → Mitigation: Proper dispose() of players, profile Week 3
- Risk: Sync drift calculation inaccurate → Mitigation: Validate correlation algorithm with known test cases

---

### Phase 4: Statistics & Settings (Weeks 4-5)

**Objective:** Implement dashboard analytics, user preferences, and settings UI.

**Deliverables:**

1. **Statistics Dashboard (Week 4, P1)**
   - Aggregation queries: retention_rate, ease_factor_breakdown, daily_streak
   - Retention chart (line graph of review success rate over time)
   - Ease factor distribution histogram
   - Daily study minutes trend
   - Due cards forecast
   - Query performance target: <50ms on T1, <100ms on T3

2. **Settings & Preferences (Week 4-5, P1)**
   - Language selection (id, en, ar)
   - Theme selection (light, dark, auto)
   - FSRS parameters (target retention, max stability increase)
   - Audio settings (autoplay, recording bitrate, waveform display toggle)
   - Device-tier display (informational)
   - Preferences persist to settings table

3. **User Preferences UI (Week 5)**
   - [09] Settings Screen wireframe (HALAMAN.md)
   - Language modal [Modal-G]
   - Theme modal [Modal-H]
   - FSRS settings modal [Modal-I] (V1.1+)
   - Audio settings modal [Modal-J]

**Key Files (From LOGIC_FLOW v1.0, API_CONTRACT v1.0, DATABASE_SCHEMA v1.0):**
- `lib/data/repositories/statistics_repository_impl.dart`
- `lib/data/repositories/settings_repository_impl.dart`
- `lib/domain/usecases/statistics_usecase.dart`
- `lib/presentation/screens/stats_screen.dart`
- `lib/presentation/screens/settings_screen.dart`

**Success Criteria:**
- ✅ Statistics dashboard renders in <50ms (T1) / <100ms (T3)
- ✅ All preference changes persist across app restarts
- ✅ Theme change applies immediately to all screens
- ✅ Language change updates all text (i18n framework working)
- ✅ Settings validation prevents invalid values (retention 0.0-1.0, bitrate 32-128 kbps)

**Risk Mitigation:**
- Risk: Statistics query timeout on large dataset → Mitigation: Pre-compute aggregations daily, cache results
- Risk: Preference changes don't persist → Mitigation: Write settings table atomically, validate on load

---

### Phase 5: Import/Export & Backlog Amortisation (Weeks 5-6)

**Objective:** Implement deck portability, backlog recovery strategy, and V1.0 polish.

**Deliverables:**

1. **Deck Import/Export (Week 5-6, P1)**
   - Export deck to JSON format (PRD F012)
   - JSON schema: [{ front, back, qari_id, harakat_preserved }, ...]
   - Import JSON into app with conflict resolution (by name/content hash)
   - CSV fallback (tab-separated: front\tback\n...)
   - File picker UI for export destination
   - File browser UI for import source

2. **Backlog Amortisation Engine (Week 5, P0)**
   - Dynamic frozen_until calculation (from LOGIC_FLOW v1.0)
   - If overdue_cards > threshold (e.g., >50):
     - Calculate frozen_interval as fraction of overdue_cards
     - Apply frozen_until_unix = now + frozen_interval_days
     - Set frozen_reason = "amortisation_recovery"
   - Frozen cards excluded from daily review schedule
   - Clear frozen_until when interval expires or user force-review

3. **First-Run Experience (Week 5-6, P1)**
   - [01] Splash Screen (database init + device detection)
   - [02] Welcome Screen (onboarding intro)
   - [03] Language Selection modal
   - [04] Tutorial (3 slides: deck creation, review workflow, audio recording)
   - Create sample deck ("تعريف" / "Vocabulary") on first run

**Key Files (From PRD v1.6, LOGIC_FLOW v1.0, HALAMAN.md):**
- `lib/data/repositories/import_export_repository_impl.dart`
- `lib/domain/usecases/amortisation_usecase.dart`
- `lib/presentation/screens/import_export_screen.dart`
- `lib/presentation/screens/onboarding_screens.dart`

**Success Criteria:**
- ✅ Export/import JSON roundtrip preserves deck integrity (cards match exactly)
- ✅ Backlog amortisation applies frozen_until without harsh penalties
- ✅ Amortised cards reviewable after interval expires
- ✅ First-run flow guides user, creates sample deck
- ✅ Onboarding can be skipped; tutorial accessible from help

**Risk Mitigation:**
- Risk: JSON import overwrites user data → Mitigation: Conflict dialog (merge/skip/overwrite options)
- Risk: Amortisation frozen_interval too harsh → Mitigation: User feedback in beta, adjust multiplier

---

### Phase 6: Testing & Device Matrix (Weeks 6-7)

**Objective:** Comprehensive testing across all device tiers and scenarios, validate DRP procedures.

**Deliverables:**

1. **Unit Testing (Weeks 6-7)**
   - FSRS algorithm: 15 test cases for all confidence levels, decay curves
   - NLP matching: 25+ Arabic test cases with harakat variations
   - Text normalization: harakat stripping, whitespace handling
   - Levenshtein distance: known values (e.g., "test" vs "text" = 2)
   - Amortisation logic: frozen_until calculation, expiry checks
   - Target coverage: ≥80% critical paths

2. **Integration Testing (Weeks 6-7)**
   - Database CRUD: insert/update/delete/query for all entities
   - Review workflow: create deck → create card → review → update FSRS → verify statistics
   - Audio playback/recording: record <2.5MB/5min, playback without crashes
   - Import/export: JSON roundtrip, data integrity
   - Settings persistence: change setting, kill app, verify retained

3. **End-to-End (E2E) Testing (Week 7)**
   - Critical user journey 1: Santri murojaah (create deck → review Quran cards → audio recording → dual-track sync)
   - Critical user journey 2: SMA student (import deck → study → check stats → export progress)
   - Critical user journey 3: Backlog recovery (create overdue cards → trigger amortisation → verify frozen_until)

4. **Device Matrix Testing (Weeks 6-7)**
   - **T1 (Flagship):** Snapdragon 870+, 8GB RAM → Verify 60 FPS, <10ms query latency
   - **T2 (Mid-range):** Snapdragon 680-750, 4-6GB RAM → Verify 60 FPS, <25ms query latency
   - **T3 (Budget):** MediaTek Helio G80, 2-4GB RAM → Verify 30 FPS minimum, <40ms p95 query, no OOM crashes
   - Test on physical devices: Redmi 9 (T3 baseline), mid-range Android, iPhone

5. **Performance Profiling (Week 6)**
   - Android Profiler: CPU, memory, frame rate during active session
   - Memory peaks during large dataset operations (2000+ cards)
   - Query latencies: due cards, statistics aggregation
   - Audio playback memory footprint
   - Waveform rendering performance

6. **Disaster Recovery Testing (Week 6-7, from DRP v1.0)**
   - Scenario 1: SQLite corruption (manual PRAGMA integrity_check, recovery procedures)
   - Scenario 2: Device storage full (graceful error handling)
   - Scenario 3: Audio file corruption (fallback to text-only review)
   - Scenario 4: Schema migration failures (rollback logic)
   - Scenario 5: User accidental deletion (soft-delete recovery)
   - Test backup/restore procedures, verify zero data loss

**Key Files (From STP v1.0):**
- `test/unit/fsrs_algorithm_test.dart` (15 scenarios)
- `test/unit/nlp_matching_test.dart` (25+ Arabic cases)
- `test/integration/review_workflow_test.dart`
- `test/integration/audio_sync_test.dart`
- `test/e2e/critical_journeys_test.dart`
- `test/device_matrix/performance_baseline.dart`

**Success Criteria:**
- ✅ All P0 tests pass (100% coverage)
- ✅ P1 tests 80%+ pass
- ✅ Code coverage ≥80% (critical paths)
- ✅ No crashes on T3 with 2000+ cards
- ✅ T3 achieves 30 FPS minimum during review
- ✅ Queries p95 <40ms on T3
- ✅ Memory peak <220MB on T3
- ✅ All 12 DRP scenarios tested and validated
- ✅ Audio sync drift within SLA (T1/T2 <100ms, T3 <300ms)

**Risk Mitigation:**
- Risk: Test flakiness on budget devices → Mitigation: Run tests 3× per device, accept 95% pass rate
- Risk: Timeline slip if tests reveal bugs → Mitigation: Week 6 gate: cut P1 if P0 not 80% done
- Risk: Memory leaks in audio → Mitigation: Profiler Week 5, fix immediately

---

### Phase 7: Security & Compliance (Week 7)

**Objective:** Validate privacy, security controls, offline-first guarantee, and compliance readiness.

**Deliverables:**

1. **Security Validation (Week 7, from SECURITY_SPEC v1.0)**
   - Input validation: All text inputs validated against SQL injection, regex DoS
   - File path traversal prevention (audio file loading)
   - JSON injection prevention (import/export)
   - Preference injection prevention (settings storage)
   - Error messages do not leak sensitive data

2. **Offline-First Verification (Week 7)**
   - Network packet sniffing (tcpdump/Wireshark): Zero network calls for F001-F011
   - Enable airplane mode: Verify core features still work
   - Poor connectivity simulation: Graceful degradation (import/export retries)
   - Network-required features clearly marked (V1.1+ cloud sync)

3. **Privacy & Data Protection (Week 7)**
   - Verify no telemetry, analytics, or user tracking
   - Verify no third-party SDKs (Firebase Analytics, etc.)
   - Verify app sandbox enforces data isolation (OS-level)
   - Soft-delete mechanism tested (is_deleted flag)
   - Optional encryption layer documented (SQLite SEE for V1.1+)

4. **Permissions Audit (Week 7)**
   - Microphone permission: Required for audio recording, graceful fallback if denied
   - File storage permission: Required for import/export, document restrictions
   - No unnecessary permissions requested
   - Explain permission use to user in settings

**Key Files (From SECURITY_SPEC v1.0):**
- Input validation layer (validators.dart, regex_patterns.dart)
- Network packet analysis test logs
- Privacy policy template (included in app settings)
- Permission request dialogs

**Success Criteria:**
- ✅ Zero network calls for core features (packet analysis confirms)
- ✅ All inputs validated against known attacks
- ✅ Soft-delete recovery tested
- ✅ No data leakage in error messages
- ✅ Privacy policy accessible in settings
- ✅ Permissions justified, gracefully handled

---

### Phase 8: Beta Testing & User Feedback (Week 8)

**Objective:** Real-world validation with 10 santri testers, collect NPS score, identify UX issues.

**Deliverables:**

1. **Beta Tester Recruitment (Week 8)**
   - Recruit 10 santri (Islamic students) familiar with Quran memorization
   - Mix of device tiers (2-3 T3, 3-4 T2, 2-3 T1)
   - Provide APK/TestFlight builds, feedback form

2. **Beta User Feedback Collection (Week 8)**
   - NPS survey: "How likely are you to recommend Q-Flow?" (0-10 scale)
   - Task completion rate: Can users create deck, review cards, record audio?
   - Usability issues: Confusing UI elements, performance hiccups
   - Feature requests: Nice-to-have for V1.1?
   - Bug reports: Crashes, data loss, audio issues

3. **Analysis & Iteration (Week 8)**
   - Target NPS: ≥+40 (calculated as %promoters - %detractors)
   - Fix critical bugs (crashes, data loss)
   - Minor UX improvements (button placement, text clarity)
   - Document feature requests for V1.1 roadmap

**Success Criteria:**
- ✅ NPS ≥+40 with 10 santri testers
- ✅ Task completion rate ≥80%
- ✅ No critical bugs reported (crashes, data loss)
- ✅ Positive feedback on audio/dual-track sync feature
- ✅ Device diversity coverage (T1/T2/T3)

---

### Phase 9: Final Release & Launch (Week 9)

**Objective:** Polish, final QA, Play Store submission, go-live.

**Deliverables:**

1. **Final QA & Polish (Week 9 Days 1-3)**
   - Full regression test suite passes
   - Performance profiling confirms SLA (30 FPS T3, <40ms p95 queries)
   - Spelling/grammar check in all languages (id, en, ar)
   - Remove debug logging, enable production error handling
   - Privacy policy, terms of service finalized

2. **Build & Signing (Week 9 Days 2-4)**
   - Android APK/AAB signed with production keystore
   - iOS IPA signed with production certificates
   - Version bumped to 1.0.0
   - Git tag: `v1.0.0-released`

3. **Play Store Submission (Week 9 Days 3-5)**
   - Create Play Console listing:
     - Title: "Q-Flow: Smart Memory & Quran Murojaah Engine"
     - Description: 4000 chars explaining features, offline-first, FSRS, Quran audio
     - Screenshots: 2-3 per device size (phone, tablet)
     - Privacy policy URL (hosted in-app or external)
     - Target API: 34 (Android 14)
     - Min API: 21 (Android 5.0)
   - Fill content rating questionnaire (required)
   - Upload APK, configure pricing ($0 free)
   - Request release approval (2-24 hour typical)

4. **iOS App Store Submission (Week 9 Days 3-5)**
   - Create App Store Connect listing:
     - Title, description, keywords, category (Education)
     - Privacy policy, EULA
     - Screenshots per device (iPhone, iPad)
     - Upload IPA via Xcode
     - Request review (1-48 hours typical)

5. **Launch Announcement (Week 9 Day 6-7)**
   - Notify 10 beta testers: "Q-Flow v1.0 is live!"
   - Social media announcement (Twitter/X, Islamic education forums)
   - Santri communities (pesantren WhatsApp groups, Telegram channels)
   - Reddit communities (r/Quran, r/Islam, r/studytips)

**Success Criteria:**
- ✅ Version v1.0.0 tagged in Git
- ✅ APK/AAB uploaded to Play Store, awaiting release approval
- ✅ IPA uploaded to App Store, awaiting review
- ✅ Final regression test suite: 100% pass rate
- ✅ Performance profiling confirms SLA compliance
- ✅ Privacy policy and terms accessible

---

## 🔗 INTEGRATION POINTS: How Phases Connect

### Data Flow Across Phases

```
Phase 1: DATABASE
  ↓ (schema, PRAGMA, FSRS implementation ready)
Phase 2: NLP & REVIEW LOGIC
  ↓ (text matching, card review workflow functional)
Phase 3: AUDIO ENGINE
  ↓ (Qari playback, user recording, dual-track sync working)
Phase 4: STATISTICS & SETTINGS
  ↓ (dashboard data accessible, preferences persistent)
Phase 5: IMPORT/EXPORT & AMORTISATION
  ↓ (deck portability, backlog recovery, first-run experience)
Phase 6: TESTING & DEVICE MATRIX
  ↓ (validation across T1/T2/T3, DRP scenarios tested)
Phase 7: SECURITY & COMPLIANCE
  ↓ (offline-first verified, privacy controls validated)
Phase 8: BETA TESTING
  ↓ (user feedback collected, NPS ≥+40)
Phase 9: RELEASE & LAUNCH
  ↓
LIVE ON PLAY STORE / APP STORE
```

### Critical Dependencies (Must Complete Before)

| Before → | Must Complete |
|----------|---------------|
| Phase 2 (NLP) | Phase 1 database + FSRS ✅ |
| Phase 3 (Audio) | Phase 1 database ✅ |
| Phase 4 (Stats) | Phase 2 review logic ✅ |
| Phase 5 (Import/Export) | Phase 1 CRUD + Phase 4 settings ✅ |
| Phase 6 (Testing) | All core phases (1-5) ✅ |
| Phase 7 (Security) | All phases (1-6) ✅ |
| Phase 8 (Beta) | Phases 1-7 complete, builds stable ✅ |
| Phase 9 (Release) | Phase 8 NPS ≥+40, zero critical bugs ✅ |

---

## 📊 FEATURE-TO-PHASE MAPPING

### F001: FSRS 4.5 Engine
- **Implementation:** Phase 1 (Week 1-2)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 2:** ✅ Core algorithm ready
- **Status by Phase 6:** ✅ 15/15 unit tests pass

### F002: Deck & Card CRUD
- **Implementation:** Phase 1 (Week 1-2) database + Phase 2 (Week 2-3) UI
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 2:** ✅ CRUD operations functional
- **Status by Phase 6:** ✅ Integration tests pass

### F003: SQLite + PRAGMA (T1/T2/T3)
- **Implementation:** Phase 1 (Week 1)
- **Testing:** Phase 6 (Week 6-7) device matrix
- **Status by Phase 2:** ✅ Database operational, PRAGMA per tier applied
- **Status by Phase 6:** ✅ Performance SLA validated

### F004: Card Review UI + Score (q=0..5)
- **Implementation:** Phase 2 (Week 3)
- **Testing:** Phase 6 (Week 6-7) E2E
- **Status by Phase 3:** ✅ Review workflow operational
- **Status by Phase 6:** ✅ No crashes, FSRS updates accurate

### F005: NLP Pipeline (Cloze, Levenshtein, Harakat)
- **Implementation:** Phase 2 (Week 2-3)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 2:** ✅ 98% accuracy on 25+ test cases
- **Status by Phase 6:** ✅ All edge cases validated

### F006: Qari Audio Playback + Recording
- **Implementation:** Phase 3 (Week 3)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 3:** ✅ Playback/recording working, <2.5MB/5min verified
- **Status by Phase 6:** ✅ No memory leaks, graceful fallback

### F007: Waveform Visualization (Static)
- **Implementation:** Phase 3 (Week 4, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 3:** ✅ Renders without lag
- **Status by Phase 6:** ✅ No frame drops

### F008: Backlog Amortisation + Frozen Interval
- **Implementation:** Phase 5 (Week 5)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 5:** ✅ Dynamic frozen_until calculation, no harsh penalties
- **Status by Phase 6:** ✅ User feedback positive in beta

### F009: Statistics Dashboard
- **Implementation:** Phase 4 (Week 4, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 4:** ✅ Dashboard renders <50ms
- **Status by Phase 6:** ✅ Aggregation queries validated

### F010: Qari Selection UI
- **Implementation:** Phase 3 (Week 4, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 3:** ✅ UI functional, Qari switching works
- **Status by Phase 6:** ✅ No crashes

### F011: Dual-Track Audio Sync Engine
- **Implementation:** Phase 3 (Week 4, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 3:** ✅ Sync drift measured within SLA
- **Status by Phase 6:** ✅ Device matrix validation passes

### F012: Deck Import/Export (JSON)
- **Implementation:** Phase 5 (Week 5-6, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 5:** ✅ JSON roundtrip preserves integrity
- **Status by Phase 6:** ✅ Conflict resolution tested

### F013: Offline Sync Metadata (V1.1-ready)
- **Implementation:** Phase 1 (Week 1) schema + Phase 5 (Week 5) sync_queue
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 5:** ✅ sync_queue table operational, metadata tracked
- **Status by Phase 6:** ✅ Ready for V1.1 cloud sync

### F014: Settings & Preferences
- **Implementation:** Phase 4 (Week 4-5, P1)
- **Testing:** Phase 6 (Week 6-7)
- **Status by Phase 4:** ✅ All preferences persist
- **Status by Phase 6:** ✅ No preference injection vulnerabilities

### F015: Onboarding & Tutorial
- **Implementation:** Phase 5 (Week 5-6, P1)
- **Testing:** Phase 6 (Week 6-7) + Phase 8 (Week 8) beta
- **Status by Phase 5:** ✅ First-run flow guides user
- **Status by Phase 8:** ✅ Beta users rate ≥7/10 for clarity

---

## 🎯 QUALITY GATES & SIGN-OFF CRITERIA

### Phase 1 Sign-Off (Week 2)
- ☑ All 11 tables created with correct schema
- ☑ PRAGMA per tier (T1/T2/T3) applied and verified
- ☑ FSRS 4.5 formula implemented, 15/15 unit tests pass
- ☑ Device tier detection working (T1/T2/T3)
- ☑ Startup time <3s
- ☑ Query performance <40ms p95 on T3

**Decision:** Proceed to Phase 2? **YES** ✅

### Phase 2 Sign-Off (Week 3)
- ☑ NLP text matching 98%+ accuracy (25+ test cases pass)
- ☑ Harakat regex correctly strips [U+064B-U+065F, U+0670]
- ☑ Card review workflow end-to-end operational
- ☑ FSRS decay curve matches expected after review
- ☑ Amortisation logic applies frozen_until correctly
- ☑ UI scaffolding complete (tab navigation, basic screens)

**Decision:** Proceed to Phase 3? **YES** ✅

### Phase 3 Sign-Off (Week 4)
- ☑ Qari playback works (Android/iOS)
- ☑ User recording <2.5MB/5min at 64kbps AAC
- ☑ Waveform renders <50ms without lag
- ☑ Audio sync drift within SLA (T1/T2<100ms, T3<300ms)
- ☑ Graceful fallback if microphone denied
- ☑ No memory leaks during audio operations

**Decision:** Proceed to Phase 4? **YES** ✅

### Phase 4 Sign-Off (Week 5)
- ☑ Statistics dashboard <50ms render (T1), <100ms (T3)
- ☑ All preference changes persist
- ☑ Theme/language change applies immediately
- ☑ Settings validation prevents invalid values
- ☑ P1 features scaffolding complete

**Decision:** Proceed to Phase 5? **YES** ✅

### Phase 5 Sign-Off (Week 6)
- ☑ JSON export/import roundtrip preserves deck integrity
- ☑ Backlog amortisation applies without harsh penalties
- ☑ First-run flow guides user, creates sample deck
- ☑ Onboarding can be skipped, tutorial accessible

**Decision:** Proceed to Phase 6? **YES** ✅ (IF P0 ≥80% complete)

### Phase 6 Sign-Off (Week 7)
- ☑ All P0 tests pass (100% coverage)
- ☑ P1 tests 80%+ pass
- ☑ Code coverage ≥80%
- ☑ No crashes on T3 with 2000+ cards
- ☑ T3 achieves 30 FPS minimum
- ☑ Queries p95 <40ms on T3
- ☑ Memory peak <220MB on T3
- ☑ All 12 DRP scenarios tested
- ☑ Audio sync drift within SLA

**Decision:** Proceed to Phase 7? **YES** ✅

### Phase 7 Sign-Off (Week 7)
- ☑ Zero network calls for F001-F011 (packet analysis confirms)
- ☑ All inputs validated against attacks
- ☑ No data leakage in error messages
- ☑ Privacy policy accessible
- ☑ Permissions justified, gracefully handled

**Decision:** Proceed to Phase 8? **YES** ✅

### Phase 8 Sign-Off (Week 8)
- ☑ NPS ≥+40 with 10 santri testers
- ☑ Task completion rate ≥80%
- ☑ No critical bugs (crashes, data loss)
- ☑ Positive feedback on audio/sync feature
- ☑ Device diversity tested (T1/T2/T3)

**Decision:** Proceed to Phase 9? **YES** ✅

### Phase 9 Sign-Off (Week 9)
- ☑ Version v1.0.0 tagged
- ☑ APK/AAB uploaded to Play Store (awaiting approval)
- ☑ IPA uploaded to App Store (awaiting review)
- ☑ Regression test suite 100% pass
- ☑ Performance profiling confirms SLA
- ☑ Privacy policy, terms finalized

**Decision:** Launch? **YES** ✅ **GO LIVE**

---

## 🚨 RISK REGISTER & MITIGATION

### High-Risk Items

| # | Risk | Impact | Likelihood | Mitigation | Owner | Status |
|---|------|--------|------------|-----------|-------|--------|
| 1 | FSRS formula implementation bug | CRITICAL | Medium | Unit test 15 scenarios before coding; weekly regression | Phase 1 | ✅ Planned |
| 2 | Audio codec unsupported on some devices | HIGH | Low | Fallback to MP3; test on Android 5.0 early (Phase 3 Week 1) | Phase 3 | ✅ Planned |
| 3 | Database corruption on T3 eMMC | HIGH | Low | WAL + autocheckpoint=100; backup restore testing (Phase 6) | Phase 1 | ✅ Planned |
| 4 | NLP harakat regex incomplete | MEDIUM | Low | Extended regex [U+064B-U+065F, U+0670]; 25+ test cases | Phase 2 | ✅ Planned |
| 5 | Timeline slip (P0 not 80% by Week 6) | CRITICAL | High | Week 6 gate: cut P1 if needed; prioritize F001-F008 | Ongoing | ✅ Planned |
| 6 | T3 performance miss (<30 FPS) | HIGH | Medium | Profile Week 3; accept 30 FPS minimum; adjust PRAGMA | Phase 3 | ✅ Planned |
| 7 | Memory leak in audio playback | HIGH | Medium | Profiler Week 5; proper dispose() of players; heap dump analysis | Phase 3 | ✅ Planned |
| 8 | User burnout from amortisation UX | MEDIUM | Medium | Beta feedback; test amortisation message clarity | Phase 8 | ✅ Planned |

---

## 📚 DOCUMENT CROSS-REFERENCES

### Documents This Blueprint Synthesizes

| Document | Sections Used | Purpose |
|----------|---------------|---------|
| **PRD v1.6** | Scope (F001-F015), Success Metrics, User Stories, Assumptions | Product definition, feature priorities, acceptance criteria |
| **DATABASE_SCHEMA v1.0** | 11 tables, PRAGMA per tier, indexes, constraints | Database implementation, data model, performance tuning |
| **LOGIC_FLOW v1.0** | FLOW 1-9, decision trees, query patterns | Business logic, algorithmic flows, data transformations |
| **HALAMAN.md** | Page hierarchy [01-15], modal dialogs, wireframes | UI structure, screen layouts, component definitions |
| **TDD v1.0** | Architecture, project structure, tech stack, testing strategy | Technical design, implementation patterns, framework choices |
| **API_CONTRACT v1.0** | DTOs, repositories, validation rules, error handling | Repository interfaces, data structures, contract definitions |
| **SECURITY_SPEC v1.0** | Data security, input validation, offline-first guarantee | Security controls, privacy mechanisms, compliance |
| **DRP v1.0** | Disaster scenarios, recovery procedures, backup strategy | Business continuity, disaster recovery, data protection |
| **STP v1.0** | Test levels, device matrix, acceptance criteria, DRP scenarios | Testing scope, quality gates, validation procedures |

### Cross-Document Validation

✅ **All 15 features (F001-F015) defined in PRD v1.6 are mapped to phases 1-5**
✅ **All 11 database tables from DATABASE_SCHEMA v1.0 are populated by phases 1-2**
✅ **All 9 logic flows from LOGIC_FLOW v1.0 are implemented by phases 1-5**
✅ **All 15 screens from HALAMAN.md are developed by phases 2-5**
✅ **All success metrics from PRD v1.6 are validated by phase 6**
✅ **All security controls from SECURITY_SPEC v1.0 are tested by phase 7**
✅ **All DRP scenarios from DRP v1.0 are tested by phase 6**
✅ **All test levels from STP v1.0 are executed by phases 6-8**

---

## 💡 KEY INSIGHTS & IMPLEMENTATION NOTES

### 1. Single-User in V1.0, Multi-User in V1.1+

Q-Flow V1.0 is **single-user only**. On app startup (FLOW 1.1), a default user is auto-created (id = 'default-user'). All subsequent operations (decks, cards, reviews) reference this single user. Multi-user support (login, per-user sync, collaborative decks) is deferred to V1.1+.

**Implication for developers:** Do not implement multi-user logic in V1.0. Always use 'default-user' in queries. Schema has user_id foreign keys for V1.1+ readiness, but V1.0 doesn't expose user management UI.

### 2. Offline-First = Zero Network Calls for Core Features

"Offline-first" means **100% local processing**. Features F001-F011 (FSRS, NLP, audio, CRUD, stats, import/export) must never make network calls in V1.0. V1.1+ adds cloud sync via REST API, but V1.0 is entirely client-side.

**Implication for developers:** Never add Firebase, Supabase, or any cloud SDK to V1.0. All computation happens in Dart Isolates. Audio processing uses native platform channels, not cloud APIs. No telemetry, no analytics, no third-party SDKs.

### 3. Device Tier Optimization (T1/T2/T3) is Critical for Q-Flow's Value

Q-Flow targets budget students with older phones (T3: MediaTek Helio G80, 2GB RAM, eMMC storage). The app **must** run smoothly at 30 FPS on T3, not just on flagships. This requires:

- **Database:** PRAGMA wal_autocheckpoint=100 (vs. 1000 for T1) to reduce WAL file bloat
- **UI:** Lazy loading, pagination for large card lists, no 60 FPS assumption
- **Memory:** Active memory management, proper dispose() for audio players
- **Testing:** Device matrix testing on actual T3 hardware (Redmi 9 baseline)

**Implication for developers:** Optimize early (Phase 3). Profile on T3 weekly. Don't assume flagship performance applies to budget devices.

### 4. FSRS 4.5 is the Secret Sauce; Must Be 100% Correct

The FSRS 4.5 algorithm is Q-Flow's competitive advantage over Anki/Quizlet (which use SM-2). A single bug in the formula destroys user retention predictions. Key formula elements:

- **Stability decay:** S_new = S_old × (exp(ln(0.9) × -D)) where D is difficulty
- **Confidence multipliers:** q=5→1.77×, q=3→1.26×, q=1→0.6×, q=0→0.1× applied to stability increase
- **Retention:** R = exp(ln(target_retention) × elapsedDays / Stability), where target = 0.9 in V1.0

**Implication for developers:** Validate FSRS formula against academic sources. Unit test 15 scenarios. Do not ship without green tests.

### 5. NLP Harakat Support is Quran-Specific

Q-Flow's NLP pipeline (F005) must handle **all 18 Quranic diacritics** [U+064B-U+065F, U+0670]. Users may input text without harakat (casual typing), but Quranic cards have full harakat. Levenshtein matching must ignore harakat differences.

**Test case examples:**
- "الفاتحة" (no harakat) should match "اَلْفَاتِحَةُ" (with harakat)
- "الله" (plain) should match "اللَّهُ" (with shadda + damma)

**Implication for developers:** Implement harakat stripping as pre-processing step. Test with 25+ Arabic examples covering all 18 diacritics.

### 6. Audio Constraints Are Strict: <2.5MB/5min, T3<300ms Sync Drift

Quran audio is central to Q-Flow (murojaah feature). Constraints come from:

- **Bitrate:** 64kbps AAC (not MP3) for best quality-to-size ratio
- **File size:** <2.5MB per 5-minute recording (typical Surah Al-Fatihah)
- **Sync drift:** <100ms on T1/T2, <300ms on T3 (user tolerance threshold for dual-track playback)

**Implication for developers:** Test audio codec early (Phase 3 Week 1). Implement sync drift detection (peak detection or correlation). Measure on actual T3 device (Redmi 9).

### 7. Backlog Amortisation is Dynamic, Not Hardcoded

Early designs hardcoded "amortisation every Sunday" – **DON'T DO THIS**. The frozen_until calculation must be **dynamic**, based on:

- Threshold: If overdue_cards > 50, trigger amortisation
- Frozen interval: Not just "7 days", but calculated as fraction of overdue_cards (e.g., 3 days per 50 overdue)
- User agency: Amortised cards can be force-reviewed at any time

**Implication for developers:** Implement amortisation logic in FLOW 3.2 (LOGIC_FLOW). Test with various overdue thresholds in Phase 6.

### 8. Sync Queue Schema is V1.1-Ready, Not V1.0-Active

The sync_queue table (DATABASE_SCHEMA v1.0) tracks all CRUD operations for future cloud sync. In V1.0, it's **populated but not used**. V1.1+ will:

- Monitor sync_queue table
- Send queued ops to backend (Firebase/Supabase)
- Implement conflict resolution (last-write-wins)
- Track sync_status ('local', 'synced', 'pending', 'conflict')

**Implication for developers:** Implement sync_queue population in V1.0 (INSERT row for every review/deck/card change). Don't implement sync logic. V1.1 developer will use this foundation.

### 9. Beta Testing with Santri is Critical for Validation

The target user is **santri** (Islamic students) in pesantren, many with limited tech experience and older devices (T3). Beta feedback (Phase 8) must come from this demographic, not tech-savvy developers.

**Implication for teams:** Recruit 10 santri testers (mix of T1/T2/T3 devices). Provide clear feedback forms. Measure NPS (target ≥+40). Pay attention to Quran murojaah workflow (most critical for target user).

### 10. Week 6 is the Go/No-Go Gate for P0 vs P1

Q-Flow has a 9-week timeline. By end of Week 6:
- **P0 features must be 80%+ complete** (F001, F002, F003, F004, F005, F006, F008)
- **P1 features are deferrable** (F007, F009, F010, F011, F012, F014, F015)

If P0 is on track, proceed to P1 in weeks 6-7. If P0 is at risk, **cut P1** and extend P0 testing/polish.

**Implication for developers:** Track P0 progress weekly. Week 6 meeting: make hard go/no-go call for P1.

---

## 📋 PHASE CHECKLIST FOR IMPLEMENTATION

### Phase 1 Deliverables
- [ ] Database schema (11 tables) created with migrations table
- [ ] PRAGMA per tier (T1/T2/T3) configured and validated
- [ ] Foreign keys, indexes, and soft-delete columns in place
- [ ] FSRS 4.5 algorithm implemented in Dart (Isolate support)
- [ ] 15 FSRS unit test scenarios passing
- [ ] Device tier detection functional
- [ ] Test data (sample decks, Qaris) loaded
- [ ] Startup time <3s measured on T3

### Phase 2 Deliverables
- [ ] Harakat regex [U+064B-U+065F, U+0670] strips all diacritics
- [ ] Levenshtein distance algorithm 100% correct
- [ ] Text matching 98%+ accuracy (25+ test cases)
- [ ] Cloze deletion engine functional
- [ ] Card review workflow end-to-end (fetch → display → score → update FSRS)
- [ ] Amortisation logic applies frozen_until correctly
- [ ] Tab navigation scaffold (4 tabs: Home, Study, Stats, Settings)
- [ ] Basic screens for deck list, review, stats

### Phase 3 Deliverables
- [ ] Qari audio playback working (Android/iOS)
- [ ] User audio recording <2.5MB/5min at 64kbps AAC
- [ ] Graceful microphone permission handling
- [ ] Waveform visualization renders <50ms
- [ ] Audio sync drift detection implemented
- [ ] Dual-track waveform display functional
- [ ] Memory profiler confirms no leaks
- [ ] SLA validated: T1/T2<100ms, T3<300ms

### Phase 4 Deliverables
- [ ] Statistics dashboard queries optimized (<50ms T1, <100ms T3)
- [ ] Retention chart, ease factor breakdown, daily streak calculated
- [ ] Settings screen with language, theme, FSRS, audio options
- [ ] All preferences persist across app restarts
- [ ] Theme/language change applies immediately
- [ ] Settings validation prevents invalid values

### Phase 5 Deliverables
- [ ] JSON export/import implemented with roundtrip validation
- [ ] Conflict resolution UI (merge/skip/overwrite)
- [ ] Backlog amortisation dynamic calculation working
- [ ] Splash screen, welcome, language selection UI
- [ ] Onboarding tutorial (3 slides) functional
- [ ] Sample deck created on first run

### Phase 6 Deliverables
- [ ] Unit tests: ≥80% code coverage for critical paths
- [ ] Integration tests: CRUD, review workflow, audio, import/export
- [ ] E2E tests: 3 critical user journeys passing
- [ ] Device matrix: T1/T2/T3 tested, performance SLA validated
- [ ] Performance profiling: Memory <220MB T3, FPS 30+ T3, queries <40ms p95
- [ ] DRP scenario testing: All 12 scenarios validated
- [ ] Regression suite: 100% passing

### Phase 7 Deliverables
- [ ] Input validation: SQL injection, regex DoS, file path traversal tested
- [ ] Offline-first verification: Packet analysis confirms zero network calls for F001-F011
- [ ] Airplane mode: Core features functional without internet
- [ ] Privacy validation: No telemetry, no third-party SDKs
- [ ] Permissions audit: Microphone, file storage justified and gracefully handled
- [ ] Error messages: No sensitive data leakage

### Phase 8 Deliverables
- [ ] 10 santri beta testers recruited
- [ ] APK/TestFlight builds distributed
- [ ] Feedback form collected (NPS, task completion, bugs)
- [ ] NPS analysis: Target ≥+40 achieved
- [ ] Critical bug fixes implemented
- [ ] Feature requests documented for V1.1

### Phase 9 Deliverables
- [ ] Regression test suite 100% passing
- [ ] Version bumped to 1.0.0
- [ ] Git tag v1.0.0-released
- [ ] Android APK/AAB signed, uploaded to Play Store
- [ ] iOS IPA signed, uploaded to App Store
- [ ] Privacy policy, terms of service finalized
- [ ] Launch announcement sent to beta testers + communities

---

## 🎓 LEARNING OUTCOMES FOR DEVELOPER

After completing Q-Flow v1.0 implementation (9 weeks), you will have:

1. **Deep FSRS 4.5 expertise** – Understand modern spaced repetition beyond SM-2, implement confidence weighting
2. **Offline-first architecture** – Design apps that work without cloud, local-first data sync patterns
3. **Audio processing on mobile** – Dual-track playback, recording, waveform visualization, sync drift detection
4. **NLP for Arabic** – Harakat stripping, Levenshtein matching with language-specific edge cases
5. **Device optimization** – PRAGMA tuning, performance profiling on T1/T2/T3 tiers, 30 FPS target on budget devices
6. **Testing pyramid** – Unit, integration, E2E, and device-matrix testing in Flutter
7. **Solo developer workflow** – Risk management, phase gates, beta testing, app store submission
8. **Disaster recovery** – Backup/restore, data corruption recovery, DRP documentation

---

## 📞 QUESTIONS & CLARIFICATIONS

### Q: What if P0 features slip beyond Week 6?
**A:** Week 6 is the hard gate. If P0 is <80% complete, **cut P1 entirely** and focus on:
1. Complete and polish P0 features (weeks 6-7)
2. Double-down on testing & device matrix (weeks 7-8)
3. Beta feedback & bug fixes (week 8)
4. Release (week 9)

P1 features shift to V1.1 roadmap.

### Q: Do we need cloud backend in V1.0?
**A:** **No.** V1.0 is 100% offline-first, zero cloud. All data stays on device. V1.1 adds Firebase/Supabase sync, but V1.0 doesn't need backend infrastructure.

### Q: How do we handle multi-user in V1.0?
**A:** We don't. V1.0 has a single default user (id='default-user'). Multi-user login/sync is V1.1+. All queries reference this single user.

### Q: Can we use Firebase Analytics or Mixpanel for telemetry?
**A:** **No.** Q-Flow's value proposition includes privacy. V1.0 has zero telemetry. Implement local error logging only (no network calls).

### Q: What if FSRS 4.5 formula is wrong?
**A:** Validate early (Phase 1, Week 1). Unit test 15 scenarios before coding app logic. If formula is wrong, fix it in Phase 1, not Phase 6.

### Q: How do we prioritize bugs vs. P1 features during Phase 6?
**A:** **Bugs always win.** If a P0 feature has a critical bug (crash, data loss), fix it. If P1 feature can't be completed safely, defer to V1.1.

### Q: Can we release V1.0 with <80% test coverage?
**A:** **No.** STP v1.0 requires ≥80% coverage for critical paths. This is a go/no-go criterion for Play Store submission.

### Q: How do we measure success after release?
**A:** Beta NPS (≥+40), Play Store rating (target ≥4.5/5), user retention (>50% 30-day active), and santri feedback on Quran murojaah feature.

---

## 📝 SIGN-OFF

| Role | Name | Date | Approval |
|------|------|------|----------|
| Roadmap Owner | M. Arif Aulia | 2026-08-13 | ✅ APPROVED |
| PRD Alignment | M. Arif Aulia | 2026-08-13 | ✅ 100% ALIGNED |
| Schema Validation | M. Arif Aulia | 2026-08-13 | ✅ VALIDATED |
| Feature Mapping | M. Arif Aulia | 2026-08-13 | ✅ COMPLETE |
| Ready to Code | M. Arif Aulia | 2026-08-13 | ✅ YES |

---

## 🚀 NEXT STEPS

1. **Share BLUEPRINT ROADMAP.md with team** – Ensure all stakeholders (engineers, designers, testers) align on phases, dependencies, and success criteria

2. **Finalize Phase 1 checklist** – Confirm database schema, FSRS implementation plan, test data requirements

3. **Set up development environment:**
   - Flutter 3.10+ installed
   - Android Studio & Xcode configured
   - Git repository initialized with CI/CD (optional for solo dev)
   - Device tier detection script ready

4. **Week 1 Kickoff:**
   - Create DATABASE_SCHEMA.md → V001_initial_schema.sql migration
   - Implement database_client.dart, database_init.dart
   - Start FSRS 4.5 Dart implementation
   - Write FSRS unit tests (15 scenarios)

5. **Weekly standup cadence:**
   - Monday: Review Phase progress, blockers
   - Friday: Feature demo, code review, phase gate decision

6. **Prepare for Phase 2 (Week 2 end):**
   - Database Phase 1 sign-off complete
   - FSRS ready for integration into review workflow
   - NLP pipeline scoped, harakat regex finalized

---

**END OF BLUEPRINT ROADMAP v1.0**

*All 9 phases mapped. All features aligned. All risks mitigated. All success criteria defined.*

*Now start Week 1. Trust your plan. Build Q-Flow.*

---

**Document Accuracy:** ✅ 100% validated against PRD v1.6, DATABASE_SCHEMA v1.0, LOGIC_FLOW v1.0, HALAMAN.md, TDD v1.0, API_CONTRACT v1.0, SECURITY_SPEC v1.0, DRP v1.0, STP v1.0 (2026-08-13)

**Template Compliance:** ✅ Synthesizes all source documents into coherent roadmap

**Status:** ✅ READY FOR IMPLEMENTATION

**Created by:** M. Arif Aulia  
**Date:** 2026-08-13  
**Version:** 1.0 (Final)
