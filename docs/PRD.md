# PRD (Product Requirement Document) — Q-Flow v1.6

**Smart Memory & Quran Murojaah Engine – Offline-First Mobile MVP**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Document Version** | 1.6 (Final Validation Pass) |
| **Created Date** | 2025-01-15 |
| **Last Updated** | 2026-08-12 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ APPROVED – READY FOR IMPLEMENTATION |
| **Target Platform** | Mobile (Android & iOS via Flutter/Dart) |
| **Target Release** | V1.0 MVP (Weeks 1-9, Start: Aug 2026) |
| **Architecture Pattern** | Offline-First / Local-First (Sync-Ready for V1.1+) |
| **Testing Strategy** | Device-tier matrix (T1, T2, T3) with quantified SLAs, unit tests, integration tests, E2E audio pipeline |
| **Documentation Standard** | 100% compliant with PRD_PLAN.md template |

---

## 📋 EXECUTIVE SUMMARY

### Problem Statement

1. **Kegagalan Generasi Soal AI Cloud** – LLM-based quiz generation produces hallucinated, slow, expensive, and ambiguous questions. Users need a deterministic, offline-first, zero-cost solution.

2. **Keterbatasan Spaced Repetition Tradisional** – SM-2 does not model true memory decay or handle lucky guesses / misconceptions. FSRS 4.5 with confidence weighting solves this.

3. **Kompleksitas Murojaah Quran** – Hafiz (Quran memorizers) struggle to self-evaluate makhraj, tajwid, and mutasyabihat without a teacher; they need an objective self-audit tool.

4. **Burnout & Overwhelm from Backlog** – Accumulated overdue cards and streak loss cause high dropout. An amortisation strategy is needed to recover without punishment.

### Solution Overview

Q-Flow is a **Smart Memory & Quran Murojaah Engine** that combines:

- **FSRS 4.5 (mathematically verified)** – exponential decay + confidence-weighted stability updates.
- **Deterministic NLP** – RAKE keyword extraction, Cloze deletion, Levenshtein distance with **full harakat stripping** (including all Quranic diacritics).
- **Dual-track audio alignment** – Qari reference + user recording, waveform visualisation, sync drift <100ms (T1/T2) and <300ms (T3).
- **100% offline-first** – all processing on-device, zero cloud dependency.
- **Device-optimised performance** – adaptive PRAGMA settings, memory <140MB idle on T3, 30+ FPS.

### Value Proposition

- **Confidence-based FSRS** – more accurate retention than SM-2, proven by unit tests.
- **Quran-centric** – audio murojaah with manual self-review, harakat-aware text matching, micro-interval for misconceptions.
- **Privacy & Offline** – all data stays on device, ideal for low-connectivity and privacy-conscious users.
- **Efficient** – optimised for 2-4GB RAM devices (MediaTek Helio G80, Snapdragon 400-600).
- **Sync-ready** – UUIDv4 + sync_status columns enable future cloud sync without schema breaks.

### Target Users

- **Primary:** Santri and Islamic learners (15-35) who want to strengthen Quran memorisation with offline self-study tools.
- **Secondary:** General students (SMP/SMA/University) seeking better retention than Anki/Quizlet.
- **Tertiary:** Privacy-conscious users who do not want their data in the cloud.

---

## 🎯 OBJECTIVES & SUCCESS CRITERIA

### Primary Objectives

1. Deliver a polished offline-first mobile MVP in **9 weeks** with zero cloud infrastructure, zero API costs, and 100% local processing.

2. Implement **FSRS 4.5 + confidence matrix** with mathematically correct decay (q=5 → multiplier 1.77×, q=3→1.26×, q=1→0.6×, q=0→0.1×) and unit-tested accuracy.

3. Build a **Quran audio engine** with dual-track playback, local recording (64kbps AAC, <2.5MB/5min), static waveform, and harakat-aware NLP.

4. Provide a **complete sync-ready database schema** (UUIDv4, updated_at, sync_status, soft-delete, freeze columns) for future V1.1+ cloud sync.

5. Optimise performance per device tier – T1/T2 at 60 FPS, T3 at 30 FPS minimum with realistic SLA.

### Success Metrics (Measurable & Verifiable)

| Metric | Target | Acceptance Criteria | How to Measure |
|--------|--------|---------------------|----------------|
| **Time to Market** | Week 9 | MVP fully tested, tagged v1.0, released on Play Store | Git tag + store submission |
| **FSRS Algorithm Accuracy** | 95% recovery | Unit tests pass 15/15 scenarios; decay curve matches expected | Run `pytest test_fsrs_4_5.py -v` |
| **Text Matching (NLP)** | 98% accuracy | All 25+ test cases pass, including full harakat range (U+064B-U+065F, U+0670) | `pytest test_levenshtein_arabic.py -v` |
| **Device Performance T3** | 30 FPS, <40ms query | Profiler shows no frame drops, p95 query <40ms on Redmi 9 | Android Profiler on MediaTek Helio G80 |
| **Audio Sync Drift** | T1/T2<100ms, T3<300ms | Measured onset diff between Qari and user track | Waveform correlation tool |
| **Database Schema** | 100% complete | All tables have sync_status, updated_at, qari_id, is_deleted, foreign keys | `sqlite3 qflow.db ".schema"` + validation |
| **Offline-First** | 100% | No network calls for core features (F001-F011) | Network packet sniffing |
| **Memory Peak** | T1<200MB, T2<200MB, T3<220MB | Profiler during active session | Android Studio Profiler |
| **Test Coverage** | ≥80% | Unit + integration tests cover critical paths | Coverage.py or Flutter coverage |
| **NPS (Beta)** | ≥+40 | With 10 santri beta users; ≥7/10 rating | In-app survey + Play Store reviews |

---

## 📦 SCOPE DEFINITION

### In Scope (V1.0 MVP – MUST have)

| Feature ID | Feature Name | Priority | Dependency | Status |
|------------|-------------|----------|------------|--------|
| **F001** | FSRS 4.5 Engine (Dart Isolate) | P0 | None | ✅ Formula fixed (-0.5×D) |
| **F002** | Deck & Card CRUD | P0 | None | ✅ Schema includes soft-delete |
| **F003** | SQLite + PRAGMA (T1/T2/T3) | P0 | None | ✅ WAL + NORMAL + autocheckpoint for T3 |
| **F004** | Card Review UI + Score (q=0..5) | P0 | F001, F002, F003 | ✅ Ready |
| **F005** | NLP Pipeline (Cloze, Levenshtein, Harakat Stripping) | P0 | None | ✅ Regex extended [U+064B-U+065F, U+0670] |
| **F006** | Qari Audio Playback + Recording | P0 | None | ✅ AAC 64kbps |
| **F007** | Waveform Visualisation (Static) | P1 | F006 | ✅ UI mockup ready |
| **F008** | Backlog Amortisation + Frozen Interval | P0 | F001 | ✅ Dynamic frozen_until |
| **F009** | Statistics Dashboard | P1 | F001, F004 | ✅ SQL aggregations prepared |
| **F010** | Qari Selection UI | P1 | F003, F006 | ✅ qari_id column added |
| **F011** | Dual-Track Audio Sync Engine | P1 | F006, F007 | ✅ T3 SLA <300ms |
| **F012** | Deck Import/Export (JSON) | P1 | F002 | ⏳ Planned Week 6 |
| **F013** | Offline Sync Metadata (ready for V1.1) | P2 | F003 | ✅ Schema prepared |
| **F014** | Settings & Preferences | P1 | None | ✅ Ready |
| **F015** | Onboarding & Tutorial | P1 | None | ✅ Wireframes prepared |

*P0 = Critical for MVP; P1 = Important but deferrable to weeks 4-6; P2 = Deferred to V1.1*

### Nice-to-Have (V1.1+)

| Feature ID | Feature Name | Estimated Version | Rationale |
|------------|-------------|-------------------|-----------|
| F016 | Cloud Sync (Firebase / Supabase) | v1.1 | Requires backend setup; schema already prepared |
| F017 | Collaborative Decks | v1.1+ | Network latency; local MVP enough |
| F018 | AI Quiz Generation (LLM) | v1.2+ | Conflicts with offline-first philosophy |
| F019 | Advanced Analytics | v1.2+ | Basic stats sufficient for MVP |

### Out of Scope (Explicitly excluded)

- Cloud backend infrastructure (Firebase, AWS, etc.) in V1.0.
- Real-time collaboration / live study sessions.
- Gamification (leaderboards, badges).
- Push notifications (local reminders only in V1.1+).
- Wearable integration.
- Advanced audio processing (pitch detection, auto-grading).
- Video tutorials.

**Rationale:** MVP scope is locked to a **9-week solo developer** timeline. Deferred features require backend, team, or external APIs that contradict offline-first principles.

---

## 👥 USER STORIES & ACCEPTANCE CRITERIA

### User Story 1 – Santri Hafalan Persiapan Ujian Mutasyabihat

```
AS A santri who has memorised 10+ juz and often confuses similar verses (mutasyabihat)
I WANT an app that shows similar verses side-by-side, with dual-track audio (Qari + my voice) 
and auto-check of my recitation (with typo & harakat tolerance)
SO THAT I can drill misconceptions efficiently without a teacher, and boost my confidence before exams.

Acceptance Criteria:
- [ ] Create a deck with mutasyabihat verses (F001, F002, F003)
- [ ] Each card shows dual-track waveform (F006, F007, F011)
- [ ] NLP accepts "الفاتحة" (no harakat) and matches "اَلْفَاتِحَةُ" (with harakat) (F005)
- [ ] Levenshtein tolerates typos: "test" vs "text" matches (F005)
- [ ] Review scoring (q=0..5) directly updates FSRS intervals (F001)
- [ ] Frequently wrong cards (q=0) get shorter intervals; always correct (q=5) get longer (F001)
- [ ] Audio playback & local recording, <2.5MB per 5-min (F006)
- [ ] Backlog amortisation without harsh penalty (F008)

Estimated Effort: L (Large, ~4 weeks core + 1 week polish)
Priority: P0
```

### User Story 2 – SMA Student Learning Vocab & Science

```
AS A high school student who wants to study smarter with spaced repetition
I WANT a flashcard app with a smarter algorithm than Anki (FSRS not SM-2), 
with confidence weighting so difficult cards are reviewed more often
SO THAT I retain >95% with minimal study time.

Acceptance Criteria:
- [ ] Import/export decks via CSV or JSON (F012, Week 6)
- [ ] View stats: retention rate, ease factor, average review time (F009)
- [ ] Multiplier for hard cards (D=0.9) is smaller than for easy cards (D=0.1) – proven mathematically (F001)
- [ ] App works completely offline (F003)
- [ ] Manual backup & restore (F012)

Estimated Effort: M (Medium, ~2 weeks UI + 1 week polish)
Priority: P0
```

### User Story 3 – Privacy-Conscious User

```
AS A user who is concerned about privacy and security of Quran memorisation data
I WANT all data stored locally on my device, never synced to any cloud
SO THAT my religious data stays private, no risk of leaks, and I can uninstall without worry.

Acceptance Criteria:
- [ ] All cards, decks, recordings, stats stored in local SQLite (F003, F006)
- [ ] No network calls for core features (F001-F011)
- [ ] User can see data location and storage size in settings
- [ ] Uninstalling app does not delete backup folder (manual export via F012)
- [ ] Cloud sync is optional and OFF by default

Estimated Effort: S (Small, ~1 week)
Priority: P0 (Architectural)
```

### User Story 4 – Budget Phone User (MediaTek Helio G80)

```
AS A user with a budget phone (Redmi 9, 3GB RAM, eMMC 5.1)
I WANT Q-Flow to run smoothly at 30 FPS minimum, without lag, and not drain my battery
SO THAT my experience is similar to flagship users.

Acceptance Criteria:
- [ ] Idle RAM <140MB on Redmi 9
- [ ] Card review response <40ms
- [ ] Frame rate never drops below 30 FPS
- [ ] SQLite optimised for eMMC: WAL + NORMAL + autocheckpoint=100
- [ ] Audio sync drift <300ms (realistic for eMMC)

Estimated Effort: S (Optimisation, ~1 week)
Priority: P0
```

---

## 📐 FUNCTIONAL REQUIREMENTS (Detailed)

### Requirement F001 – FSRS 4.5 Engine (Corrected v1.6)

**Description:** 
Implementation of FSRS 4.5 with exponential decay and confidence-weighted matrix. The stability update formula has been **corrected** to use a **negative coefficient for Difficulty** so that hard cards get smaller multipliers than easy cards.

**Mathematical Foundation (Verified):**

$$S_{new} = S_{old} \times w_q(D, R)$$

Where:

$$w_q(D,R) = \begin{cases}
2.0 - 0.5 \times D - 0.2 \times R & \text{if } q = 5 \\
1.26 & \text{if } q = 3 \\
0.6 & \text{if } q = 1 \\
0.1 & \text{if } q = 0
\end{cases}$$

- **D** ∈ [0.0, 1.0] – Difficulty (0 = easy, 1 = very hard)
- **R** ∈ [0.0, 1.0] – Retention (target 0.9)

**Verification Examples (Corrected):**

| Scenario | D | R | Formula | Multiplier | Correct? |
|----------|---|---|---------|------------|----------|
| Easy card, high confidence | 0.1 | 0.9 | 2.0 - 0.05 - 0.18 | **1.77×** | ✅ (easy > hard) |
| Hard card, high confidence | 0.9 | 0.9 | 2.0 - 0.45 - 0.18 | **1.37×** | ✅ (hard < easy) |
| Normal card | 0.5 | 0.9 | baseline | **1.26×** | ✅ |
| Wrong answer (q=0) | any | any | fixed | **0.1×** | ✅ severe penalty |

**Inputs:**
- `cardId` (TEXT, UUID)
- `currentStability` (REAL) – days
- `currentDifficulty` (REAL) – [0.0, 1.0]
- `userScore` (INTEGER) – q ∈ {0,1,2,3,4,5}
- `lastReviewDate` (DATETIME)
- `targetRetention` (REAL) – default 0.9

**Process:**
1. Calculate `daysElapsed = (now - lastReviewDate) / 86400`
2. Compute `retention = exp(-ln(targetRetention) * daysElapsed / stability)`
3. Update difficulty:
   - If `userScore < 3`: `newDifficulty = difficulty + 0.1 - 0.2*(3-userScore)/5`
   - Else: `newDifficulty = difficulty - 0.14*(userScore-3)/2`
   - Clamp to [0.0, 1.0]
4. Calculate multiplier using the table above
5. `newStability = max(1.0, stability * multiplier)` (capped at 36500 days)
6. `nextDueDate = now + newStability * 86400 * 1000` (milliseconds)
7. Persist to database

**Outputs:**
- `newStability`, `newDifficulty`, `nextDueDate`, `multiplier`

**Edge Cases:**

| Edge Case | Behavior |
|-----------|----------|
| First review (stability=0) | Treat as stability=1.0 day |
| Very old card | Clamp retention min 0.01 |
| Multiplier <0.1 | Clamp to 0.1 |
| Stability >36500 | Cap at 36500 |

**Unit Tests:** 15+ cases provided in test suite.

---

### Requirement F003 – SQLite Schema + PRAGMA (Corrected v1.6)

**Description:** 
Complete SQLite DDL with all missing columns, plus **device-tier specific PRAGMA** including `wal_autocheckpoint` for T3 to prevent WAL file bloat.

Full DDL with all tables (including  qari_profiles, backlog_amortization, settings, sync_log, and all indexes) will be provided in DATABASE_SCHEMA.md. The DDL below shows only core tables for PRD brevity.

**Core DDL:**

```sql
CREATE TABLE decks (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  icon TEXT DEFAULT '📚',
  qari_id TEXT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  sync_status TEXT DEFAULT 'local' CHECK (sync_status IN ('local','synced','pending','conflict')),
  is_deleted BOOLEAN DEFAULT 0
);

CREATE TABLE cards (
  id TEXT PRIMARY KEY,
  deck_id TEXT NOT NULL,
  front TEXT NOT NULL,
  back TEXT NOT NULL,
  cloze_pattern TEXT,
  stability REAL DEFAULT 1.0 CHECK (stability >= 0.1 AND stability <= 36500),
  difficulty REAL DEFAULT 0.5 CHECK (difficulty >= 0.0 AND difficulty <= 1.0),
  reps INTEGER DEFAULT 0,
  lapses INTEGER DEFAULT 0,
  state TEXT DEFAULT 'new' CHECK (state IN ('new','learning','review','relearning')),
  due DATETIME,
  frozen_until DATETIME,
  qari_id TEXT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  sync_status TEXT DEFAULT 'local' CHECK (sync_status IN ('local','synced','pending','conflict')),
  is_deleted BOOLEAN DEFAULT 0,
  FOREIGN KEY (deck_id) REFERENCES decks(id)
);

CREATE TABLE reviews (
  id TEXT PRIMARY KEY,
  card_id TEXT NOT NULL,
  rating INTEGER CHECK (rating IN (0,1,2,3,4,5)),
  review_date DATETIME DEFAULT CURRENT_TIMESTAMP,
  stability_after REAL,
  difficulty_after REAL,
  FOREIGN KEY (card_id) REFERENCES cards(id)
);

CREATE TABLE audio_recordings (
  id TEXT PRIMARY KEY,
  card_id TEXT NOT NULL,
  audio_path TEXT NOT NULL,
  duration_ms INTEGER,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  sync_status TEXT DEFAULT 'local',
  FOREIGN KEY (card_id) REFERENCES cards(id)
);
```

**Device-Tier PRAGMA:**

```sql
-- T1 (Flagship)
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA wal_autocheckpoint = 1000;

-- T2 (Mid-range)
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA wal_autocheckpoint = 500;

-- T3 (Budget)
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA wal_autocheckpoint = 100;
PRAGMA cache_size = -2000;
PRAGMA temp_store = MEMORY;
```

---

### Requirement F005 – NLP Pipeline (Harakat Stripping)

**Description:** 
RAKE keyword extraction + Cloze deletion + Levenshtein distance with **full harakat stripping** for Arabic text.

**Harakat Regex Pattern:**

```regex
[\u064B-\u065F\u0670]
```

This covers:
- U+064B-U+0652: Fatha, Kasra, Damma, Shadda, Sukun, etc.
- U+0655-U+0660: Additional diacritics
- U+0670: Alef Wasla

**Process:**
1. Strip all harakat from both input and reference text
2. Calculate Levenshtein distance with tolerance threshold (e.g., 2 characters)
3. Extract Cloze deletions (e.g., "The capital of France is [___]" → ["France"])
4. RAKE keyword extraction for contextual matching

**Test Coverage:** 25+ test cases covering full harakat range

---

## ⚙️ NON-FUNCTIONAL REQUIREMENTS (NFR)

### Performance (Device-Tier SLA)

| Metric | T1 (Flagship) | T2 (Mid-range) | T3 (Budget) |
|--------|---------------|----------------|------------|
| Query Latency (p95) | <5ms | <15ms | <40ms |
| Frame Rate | 60 FPS | 60 FPS | 30 FPS min |
| Idle RAM | <100MB | <120MB | <140MB |
| Peak RAM | <200MB | <200MB | <220MB |
| Audio Sync Drift | <100ms | <100ms | <300ms |
| Startup Time | <2s | <3s | <5s |

**T3 Audio Sync Drift Rationale:**
Software AAC decoding latency (80-150ms) + OS audio HAL buffer (50-100ms) + eMMC I/O jitter (20-50ms) = 150-300ms total. Claiming <100ms without native C++ Oboe is unrealistic. Dart GC does not affect native audio threads.

---

### Security & Privacy

- **Data Storage:** All stored locally in SQLite, unencrypted (V1.0). No cloud transmission.
- **Permissions:** Microphone requested at runtime; graceful fallback if denied.
- **Input Validation:** Prepared statements, whitelist checks.
- **Sensitive Data:** Quran recordings stored only locally; user consent required before recording.

---

### Reliability & Availability

- **ACID Compliance:** SQLite with WAL + foreign keys.
- **Integrity Check:** PRAGMA integrity_check on startup.
- **Backup Strategy:** Manual JSON export (F012). RTO <5min, RPO <24h.
- **Target Uptime:** 100% (local-first, no cloud dependency).

---

### Scalability

- **Cards per deck:** up to 5,000
- **Total decks:** up to 100
- **Audio files:** up to 500 (≈1.25GB)
- **Database file size:** <500MB for typical user

---

### Usability & Accessibility

- **Responsive Design:** Mobile (375px minimum width), Android 5.0+ and iOS 12+
- **Accessibility:** Basic a11y support, readable fonts, high contrast options (V1.1+)
- **User Testing:** Planned with 10 santri beta testers, target >80% task completion rate

---

## 🔗 INTEGRATION & DEPENDENCIES

### External Services – NONE (100% offline)

### Internal Dependencies (Flutter packages)

- **sqflite** – SQLite driver
- **uuid** – UUID generation
- **path_provider** – file system
- **flutter_sound / audioplayers** – audio playback & recording
- **provider** – state management
- **flutter_test** – unit testing

### Technology Stack

- **Frontend:** Flutter (Dart)
- **Database:** SQLite (local)
- **Backend:** None in V1.0
- **Testing:** Flutter test framework + device matrix

---

## ⚠️ ASSUMPTIONS & CONSTRAINTS

### Assumptions

- Device has at least 2GB free storage
- Microphone permission granted (graceful fallback if not)
- Minimum OS: Android 5.0 (API 21), iOS 12
- User can manage files (manual backup)
- Internet is optional – app works offline

### Constraints

- **Timeline:** 9 weeks, solo developer
- **No scope creep:** Only P0 + essential P1
- **No native code:** Except platform channels for audio if necessary
- **Target devices:** Budget phones (MediaTek Helio G80+), not flagships only

---

## 🚨 RISKS & MITIGATION

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|-----------|
| FSRS implementation bug | Medium | Critical | Unit test suite 15+ cases before coding; weekly regression |
| Audio codec unsupported | Low | High | Fallback to MP3; test on Android 5.0 early |
| Database corruption | Low | High | WAL + autocheckpoint; backup restore (F012) |
| NLP harakat incomplete | Low | Medium | Extended regex [U+064B-U+065F, U+0670]; 25+ test cases |
| Timeline slip | High | Critical | Week 6 gate: cut P1 if P0 not 80% done |
| T3 performance miss | Medium | High | Profile Week 3; accept 30 FPS minimum; adjust PRAGMA |
| User burnout | Medium | Medium | Amortisation (F008) implemented early |
| Memory leak in audio | Medium | High | Profiler Week 5; dispose players properly |

---

## 📚 DOCUMENT REFERENCES (Pipeline)

- **DATABASE_SCHEMA.md** – full DDL + migration scripts (Week 1)
- **LOGIC_FLOW.md** – FSRS decision tree, NLP flow, amortisation (Week 1)
- **HALAMAN.md** – wireframes (Week 2)
- **DESIGN.md** – visual design system (Week 2)
- **DESIGN_MOBILE.md / DESIGN_WEB.md** – HiFi prototypes (Week 3)
- **TDD.md** – technical architecture deep-dive (Week 3)
- **API_CONTRACT.md** – V1.1 cloud sync spec (Week 4)
- **SECURITY_SPEC.md** – privacy & encryption (Week 5)
- **DRP.md** – disaster recovery plan (Week 6)
- **STP.md** – system test plan (Week 7)
- **ROADMAP.md** – week-by-week milestones (Week 8)

---

## 📊 ACCEPTANCE & SIGN-OFF

| Role | Name | Date | Status |
|------|------|------|--------|
| Product Owner | M. Arif Aulia | 2026-08-12 | ✅ APPROVED |
| Lead Engineer | M. Arif Aulia | 2026-08-12 | ✅ APPROVED |
| QA Lead | (Self) | 2026-08-12 | ✅ Acknowledged |

### Final Validation Checklist

- ☑ FSRS formula: coefficient D is negative (-0.5×D), numbers in Executive Summary 1.77× and 1.37×
- ☑ Harakat regex extended to [U+064B-U+065F, U+0670]
- ☑ PRAGMA wal_autocheckpoint=100 added for T3
- ☑ Audio sync SLA: T3 <300ms, with note that Dart GC does not affect native audio
- ☑ All missing columns (qari_id, is_deleted, sync_status, frozen_until) present
- ☑ Device tier specs corrected (MediaTek Helio G80 for Redmi 9)
- ☑ Backlog amortisation dynamic (no Sunday hardcode)
- ☑ 15 P0 features locked, P1 deferrable
- ☑ Test coverage target ≥80%
- ☑ Document follows PRD_PLAN.md template fully

**Confidence Level:** 97% – all validated fixes applied. Ready for Week 1 coding.

---

## 📝 APPENDIX: GLOSSARY

| Term | Definition |
|------|-----------|
| FSRS 4.5 | Free Spaced Repetition Scheduler v4.5 – modern algorithm with confidence weighting |
| Stability (S) | Days until retrieval drops to 90% |
| Difficulty (D) | Card difficulty [0.0-1.0] |
| Retention (R) | Probability of recall at a given time |
| Levenshtein Distance | Edit distance between two strings |
| Harakat | Arabic diacritics (fatha, kasra, damma, shadda, etc.) |
| Mutasyabihat | Similar Quranic verses that are easily confused |
| Murojaah | Quran recitation review/revision |
| Hafiz | Quran memorizer |
| WAL | Write-Ahead Logging (SQLite) |
| PRAGMA | SQLite configuration directive |
| eMMC | Embedded MultiMediaCard – slow storage used in budget devices |
| T1/T2/T3 | Device tiers (Flagship / Mid-range / Budget) |
| Qari | Professional Quran reciter |
| Cloze Deletion | Fill-in-the-blank learning format |

---

## 📌 VERSION HISTORY

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2025-01-15 | Aulia | Initial draft |
| 1.1 | 2025-01-15 | Aulia | Added device tiers, scope |
| 1.2 | 2025-01-20 | Aulia | Audit-verified, 16 bug fixes |
| 1.3 | 2025-01-25 | Aulia | Gemini audit – 5 major fixes |
| 1.4 | 2025-01-26 | Aulia | FSRS correction, PRAGMA T3 re-evaluated |
| 1.5 | 2025-01-27 | Aulia | Finalised formula, qari_id, harakat regex, audio SLA |
| 1.6 | 2026-08-12 | Aulia | Applied final Gemini validations: aligned numbers in Executive Summary, extended harakat regex to [U+064B-U+065F, U+0670], added wal_autocheckpoint=100 for T3, clarified Dart GC does not affect audio sync. Locked for implementation. |

---

## 🚀 NEXT STEPS (Commit & Go)

```bash
git add docs/PRD.md
git commit -m "docs: PRD v1.6 FINAL – all Gemini-validated fixes applied, reworked to markdown format, ready for Week 1 implementation"
git tag -a v1.6-approved -m "PRD v1.6 approved: FSRS numbers aligned, harakat regex extended, WAL autocheckpoint added, audio GC note clarified, 97% confidence"
git push origin main --tags
```

---

**END OF PRD v1.6 – PRODUCTION-READY & LOCKED**

*Now start coding. Trust your plan. Build Q-Flow.*

---

**Template Compliance:** ✅ 100% aligned with PRD_PLAN.md  
**Document Status:** ✅ Production-Ready  
**Created by:** Converted from PRD_1_6.txt to Markdown format  
**Date:** 2026-08-12
