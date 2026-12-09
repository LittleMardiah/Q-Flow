-- V001_initial_schema.sql
-- Author: M. Arif Aulia
-- Date: 2026-08-13
-- Purpose: Create baseline tables for Q-Flow v1.0 MVP
-- Schema Alignment: DATABASE_SCHEMA.md v1.0 (11 tables)

-- Enable foreign keys & WAL
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

-- ============================================================================
-- 1. users - User Profile & Settings
-- ============================================================================
CREATE TABLE users (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  name TEXT NOT NULL,
  email TEXT UNIQUE,
  language_code TEXT DEFAULT 'id',              -- 'id', 'en', 'ar'
  theme_mode TEXT DEFAULT 'light',              -- 'light', 'dark', 'auto'

  -- Statistics
  total_cards_reviewed INTEGER DEFAULT 0,
  total_study_time_seconds INTEGER DEFAULT 0,
  longest_streak_days INTEGER DEFAULT 0,
  current_streak_days INTEGER DEFAULT 0,
  last_review_date TEXT,                        -- ISO8601 date

  -- FSRS Global Params (PER-USER CUSTOMIZATION - V1.1+ ONLY)
  fsrs_decay_factor REAL DEFAULT 0.5,           -- Stability decay coefficient (V1.1+)
  fsrs_retention_threshold REAL DEFAULT 0.9,    -- Target retention (V1.1+)

  -- Preferences
  autoplay_qari_audio INTEGER DEFAULT 1,        -- 1 = enabled
  recording_bitrate_kbps INTEGER DEFAULT 64,    -- AAC 64kbps for budget devices
  waveform_display_enabled INTEGER DEFAULT 1,

  -- Device Info (auto-populated)
  device_tier TEXT,                             -- 'T1', 'T2', 'T3'
  device_model TEXT,
  os_version TEXT,

  -- Sync Metadata (V1.1+)
  id_sync_status TEXT DEFAULT 'local',          -- 'local', 'synced', 'pending', 'conflict'
  created_at TEXT NOT NULL,                     -- ISO8601 timestamp
  updated_at TEXT NOT NULL,                     -- ISO8601 timestamp
  created_at_unix INTEGER NOT NULL,             -- Unix timestamp for sorting
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,                 -- 1 = soft-deleted

  UNIQUE(email)
);

CREATE INDEX idx_users_updated_at ON users(updated_at_unix DESC);
CREATE INDEX idx_users_sync_status ON users(id_sync_status) WHERE is_deleted = 0;

-- ============================================================================
-- 2. decks - Flashcard Decks
-- ============================================================================
CREATE TABLE decks (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  user_id TEXT NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  category TEXT DEFAULT 'general',              -- 'quran', 'vocabulary', 'science', etc.
  color_hex TEXT DEFAULT '#3498DB',             -- UI color
  icon_emoji TEXT DEFAULT '📚',

  -- Statistics
  total_cards INTEGER DEFAULT 0,                -- Denormalized for performance
  due_cards INTEGER DEFAULT 0,                  -- Cards due for review
  new_cards INTEGER DEFAULT 0,                  -- Unseen cards
  cards_reviewed_today INTEGER DEFAULT 0,
  daily_limit_cards INTEGER DEFAULT 20,         -- User-configurable

  -- FSRS Global Deck Settings
  fsrs_request_retention REAL DEFAULT 0.9,      -- Target retention for deck
  fsrs_max_increase REAL DEFAULT 1.5,           -- Stability increase cap (ease factor)

  -- Import/Export
  deck_version INTEGER DEFAULT 1,               -- Version for import conflicts
  source_format TEXT,                           -- 'json', 'csv', 'anki'

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_decks_user_id ON decks(user_id);
CREATE INDEX idx_decks_updated_at ON decks(updated_at_unix DESC);
CREATE INDEX idx_decks_sync_status ON decks(id_sync_status) WHERE is_deleted = 0;
CREATE INDEX idx_decks_category ON decks(category) WHERE is_deleted = 0;

-- ============================================================================
-- 3. cards - Individual Flashcards
-- ============================================================================
CREATE TABLE cards (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  deck_id TEXT NOT NULL,
  user_id TEXT NOT NULL,

  -- Card Content
  front_text TEXT NOT NULL,                     -- Question / prompt
  back_text TEXT NOT NULL,                      -- Answer / response
  front_notes TEXT,                             -- Additional context
  back_notes TEXT,

  -- Quran-Specific
  qari_id TEXT,                                 -- Foreign key to qaris table
  surah TEXT,                                   -- Quranic surah name
  ayah_start INTEGER,                           -- Ayah (verse) number
  ayah_end INTEGER,
  harakat_preserved INTEGER DEFAULT 1,          -- 1 = original harakat stored

  -- Cloze Deletion (if applicable)
  cloze_text TEXT,                              -- Text with [blank] markers
  cloze_answer_list TEXT,                       -- JSON: ["answer1", "answer2"]

  -- FSRS State (Spaced Repetition)
  fsrs_stability_days REAL DEFAULT 1.0,         -- Stability (S) in days
  fsrs_difficulty REAL DEFAULT 0.5,             -- Difficulty (D) [0.0-1.0]
  fsrs_retention_prob REAL DEFAULT 0.95,        -- Retention probability (R)
  fsrs_reps INTEGER DEFAULT 0,                  -- Repetition count
  fsrs_lapses INTEGER DEFAULT 0,                -- Times card was forgotten

  -- Review Schedule
  next_review_at TEXT,                          -- ISO8601 timestamp
  next_review_at_unix INTEGER,                  -- Unix timestamp for efficient queries
  last_review_at TEXT,
  last_review_at_unix INTEGER,

  -- Freeze / Backlog Amortisation (F008)
  frozen_until TEXT,                            -- ISO8601 timestamp; NULL = not frozen
  frozen_until_unix INTEGER,                    -- Unix timestamp
  frozen_reason TEXT,                           -- 'backlog_amortisation', 'user_pause', 'maintenance'

  -- Status Tracking
  is_new INTEGER DEFAULT 1,                     -- 1 = never reviewed
  is_suspended INTEGER DEFAULT 0,               -- 1 = user-suspended
  is_buried INTEGER DEFAULT 0,                  -- 1 = auto-buried (low priority)

  -- Audio References (Quran audio pipeline)
  qari_audio_url TEXT,                          -- Local file path or URI
  user_recording_url TEXT,                      -- Local file path to user's recording
  audio_last_played_at TEXT,

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (qari_id) REFERENCES qaris(id)
);

CREATE INDEX idx_cards_deck_id ON cards(deck_id);
CREATE INDEX idx_cards_user_id ON cards(user_id);
CREATE INDEX idx_cards_next_review ON cards(next_review_at_unix ASC) 
  WHERE is_deleted = 0 AND is_new = 0 AND is_suspended = 0;
CREATE INDEX idx_cards_qari_id ON cards(qari_id) WHERE is_deleted = 0;
CREATE INDEX idx_cards_is_new ON cards(is_new) WHERE is_deleted = 0;
CREATE INDEX idx_cards_updated_at ON cards(updated_at_unix DESC);
CREATE INDEX idx_cards_sync_status ON cards(id_sync_status) WHERE is_deleted = 0;
CREATE INDEX idx_cards_frozen_until ON cards(frozen_until_unix) 
  WHERE frozen_until_unix IS NOT NULL AND is_deleted = 0;

-- ============================================================================
-- 4. reviews - Review History & Scoring Log
-- ============================================================================
CREATE TABLE reviews (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  card_id TEXT NOT NULL,
  deck_id TEXT NOT NULL,
  user_id TEXT NOT NULL,

  -- Review Metadata
  review_date TEXT NOT NULL,                    -- ISO8601 date (YYYY-MM-DD)
  review_datetime TEXT NOT NULL,                -- ISO8601 timestamp
  review_datetime_unix INTEGER NOT NULL,

  -- Review Score & Feedback
  score INTEGER NOT NULL,                       -- 0, 1, 2, 3, 4, 5 (q in FSRS)
  score_label TEXT,                             -- 'Again', 'Hard', 'Good', 'Easy', etc.
  time_taken_ms INTEGER,                        -- Milliseconds spent on card

  -- Review Context
  review_type TEXT DEFAULT 'normal',            -- 'normal', 'cram', 'rereview'

  -- Audio Review (Quran murojaah)
  user_recording_duration_ms INTEGER,
  qari_audio_duration_ms INTEGER,
  audio_sync_drift_ms INTEGER,                  -- Sync offset between Qari + user track
  audio_quality_rating INTEGER,                 -- 1-5 rating of user's recording

  -- NLP Matching Results (F005)
  text_input TEXT,                              -- User's text response
  text_expected TEXT,                           -- Card's expected answer
  levenshtein_distance INTEGER,                 -- Edit distance
  levenshtein_ratio REAL,                       -- Normalized ratio [0.0-1.0]
  harakat_stripped_match INTEGER DEFAULT 0,    -- 1 = matched after harakat strip

  -- FSRS State After Review (for audit trail)
  fsrs_stability_before REAL,
  fsrs_difficulty_before REAL,
  fsrs_stability_after REAL,
  fsrs_difficulty_after REAL,
  fsrs_next_interval_days REAL,

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (card_id) REFERENCES cards(id) ON DELETE CASCADE,
  FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_reviews_card_id ON reviews(card_id);
CREATE INDEX idx_reviews_user_id ON reviews(user_id);
CREATE INDEX idx_reviews_review_date ON reviews(review_date DESC);
CREATE INDEX idx_reviews_review_datetime_unix ON reviews(review_datetime_unix DESC);
CREATE INDEX idx_reviews_sync_status ON reviews(id_sync_status) WHERE is_deleted = 0;
CREATE INDEX idx_reviews_score ON reviews(score) WHERE is_deleted = 0;

-- ============================================================================
-- 5. qaris - Quranic Reciters (Reference Audio)
-- ============================================================================
CREATE TABLE qaris (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  name TEXT NOT NULL UNIQUE,                    -- e.g., "Mishari Al-Ajamy"
  name_ar TEXT,                                 -- Arabic name
  recitation_style TEXT,                        -- 'tarteel' (slow), 'tajweed' (rules), 'memorization'
  country TEXT,                                 -- Origin country
  language TEXT DEFAULT 'ar',                   -- Primary language

  -- Audio Technical Specs
  audio_format TEXT DEFAULT 'AAC',              -- 'AAC', 'MP3', 'OGG'
  sample_rate_hz INTEGER DEFAULT 44100,
  bitrate_kbps INTEGER DEFAULT 128,

  -- Asset Management
  total_ayahs_available INTEGER,                -- How many Quranic verses have audio
  local_storage_path TEXT,                      -- Local directory containing audio files
  storage_size_mb REAL,                         -- Total size of Qari's audio files

  -- Metadata
  is_active INTEGER DEFAULT 1,                  -- 1 = available for use
  is_default INTEGER DEFAULT 0,                 -- 1 = pre-selected for new cards
  rating REAL,                                  -- User ratings [1.0-5.0]

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0
);

CREATE UNIQUE INDEX idx_qaris_name ON qaris(name) WHERE is_deleted = 0;
CREATE INDEX idx_qaris_is_active ON qaris(is_active) WHERE is_deleted = 0;
CREATE INDEX idx_qaris_is_default ON qaris(is_default) WHERE is_active = 1 AND is_deleted = 0;

-- ============================================================================
-- 6. audio_files - User Recordings & Metadata
-- ============================================================================
CREATE TABLE audio_files (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  card_id TEXT NOT NULL,
  user_id TEXT NOT NULL,

  -- Audio Content Metadata
  file_path TEXT NOT NULL UNIQUE,               -- Local file path: /audio/{user_id}/{card_id}/{timestamp}.aac
  file_size_bytes INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,                 -- Duration in milliseconds
  audio_format TEXT DEFAULT 'AAC',              -- Recording codec
  sample_rate_hz INTEGER DEFAULT 44100,
  bitrate_kbps INTEGER DEFAULT 64,              -- (F006): budget devices → 64kbps

  -- Recording Context
  recorded_at TEXT NOT NULL,                    -- ISO8601 timestamp
  recorded_at_unix INTEGER NOT NULL,
  review_id TEXT,                               -- Foreign key to reviews (if from review session)

  -- Quality Metrics
  peak_db REAL,                                 -- Peak volume in decibels
  rms_db REAL,                                  -- RMS volume (average loudness)
  signal_to_noise_ratio REAL,                   -- SNR estimation (V1.1+)

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (card_id) REFERENCES cards(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (review_id) REFERENCES reviews(id) ON DELETE SET NULL
);

CREATE INDEX idx_audio_files_card_id ON audio_files(card_id);
CREATE INDEX idx_audio_files_user_id ON audio_files(user_id);
CREATE INDEX idx_audio_files_recorded_at ON audio_files(recorded_at_unix DESC);
CREATE INDEX idx_audio_files_sync_status ON audio_files(id_sync_status) WHERE is_deleted = 0;

-- ============================================================================
-- 7. waveforms - Static Waveform Cache (F007)
-- ============================================================================
CREATE TABLE waveforms (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  audio_file_id TEXT NOT NULL UNIQUE,           -- Foreign key to audio_files

  -- Waveform Data
  bin_count INTEGER NOT NULL,                   -- Number of data points (e.g., 1024)
  sample_width_ms INTEGER NOT NULL,             -- Milliseconds per bin
  peak_heights TEXT NOT NULL,                   -- JSON: [0.1, 0.2, 0.15, ...] (normalized 0.0-1.0)
  rms_values TEXT,                              -- JSON: RMS per bin (optional)

  -- Computation Metadata
  computed_at TEXT NOT NULL,                    -- ISO8601 timestamp
  computed_at_unix INTEGER NOT NULL,
  cache_version INTEGER DEFAULT 1,              -- For invalidation if algorithm changes

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (audio_file_id) REFERENCES audio_files(id) ON DELETE CASCADE
);

CREATE INDEX idx_waveforms_audio_file_id ON waveforms(audio_file_id);
CREATE INDEX idx_waveforms_sync_status ON waveforms(id_sync_status) WHERE is_deleted = 0;

-- ============================================================================
-- 8. statistics - Daily & Historical Stats (F009)
-- ============================================================================
CREATE TABLE statistics (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  user_id TEXT NOT NULL,
  deck_id TEXT,                                 -- NULL = global stats

  -- Statistics Date
  stats_date TEXT NOT NULL,                     -- ISO8601 date (YYYY-MM-DD)
  stats_date_unix INTEGER NOT NULL,

  -- Daily Metrics
  cards_reviewed INTEGER DEFAULT 0,
  cards_due INTEGER DEFAULT 0,
  cards_new INTEGER DEFAULT 0,
  cards_suspended INTEGER DEFAULT 0,
  cards_buried INTEGER DEFAULT 0,

  -- Review Quality
  avg_score REAL,                               -- Average score [0-5] for the day
  score_distribution TEXT,                      -- JSON: {"0": count, "1": count, ...}
  learning_time_seconds INTEGER DEFAULT 0,
  avg_time_per_card_ms INTEGER,

  -- FSRS Metrics
  avg_stability_gained REAL,                    -- Average S increase on that day
  avg_difficulty_gained REAL,                   -- Average D increase
  retention_rate REAL,                          -- % of cards scored >=3

  -- Streak Tracking
  current_review_streak_days INTEGER DEFAULT 0, -- Consecutive days with >=1 review
  longest_review_streak_days INTEGER DEFAULT 0,

  -- Freezing & Amortisation
  cards_frozen INTEGER DEFAULT 0,
  cards_unfrozen INTEGER DEFAULT 0,

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE SET NULL,
  UNIQUE (user_id, stats_date, deck_id)
);

CREATE INDEX idx_statistics_user_id ON statistics(user_id, stats_date_unix DESC);
CREATE INDEX idx_statistics_deck_id ON statistics(deck_id, stats_date_unix DESC);
CREATE INDEX idx_statistics_sync_status ON statistics(id_sync_status) WHERE is_deleted = 0;

-- ============================================================================
-- 9. settings - User Preferences & Configuration
-- ============================================================================
CREATE TABLE settings (
  id TEXT PRIMARY KEY,                          -- UUIDv4
  user_id TEXT NOT NULL UNIQUE,

  -- Study Preferences
  daily_new_cards_limit INTEGER DEFAULT 20,
  daily_review_limit INTEGER DEFAULT 100,
  study_start_hour INTEGER DEFAULT 6,           -- 24-hour format
  study_end_hour INTEGER DEFAULT 23,

  -- Audio Preferences
  autoplay_qari_audio INTEGER DEFAULT 1,
  qari_id TEXT,                                 -- Default Qari selection
  recording_quality TEXT DEFAULT 'normal',      -- 'low' (32kbps), 'normal' (64kbps), 'high' (128kbps)

  -- Display Preferences
  theme_mode TEXT DEFAULT 'light',              -- 'light', 'dark', 'auto'
  language_code TEXT DEFAULT 'id',              -- 'id', 'en', 'ar'
  font_size_scale REAL DEFAULT 1.0,             -- 0.8-1.5
  show_phonetic_hints INTEGER DEFAULT 1,
  show_translation INTEGER DEFAULT 1,           -- tampilkan terjemahan ayat
  smooth_center_scroll INTEGER DEFAULT 1,       -- 1 = animasi halus ke ayat aktif
  hide_arabic_font_controls INTEGER DEFAULT 0,  -- 1 = sembunyikan A-/A+ Mushaf
  hide_secondary_shortcuts INTEGER DEFAULT 0,   -- 1 = sembunyikan pintasan sekunder
  calm_mushaf_mode INTEGER DEFAULT 0,           -- 1 = preset tenang Mushaf
  arabic_font_size REAL DEFAULT 28,             -- px, 22..38
  translation_font_size REAL DEFAULT 14,        -- px, 12..20

  -- Onboarding (F015) - 1 = tutorial/onboarding sudah selesai
  first_run_completed INTEGER DEFAULT 0,

  -- Notification Preferences
  enable_notifications INTEGER DEFAULT 1,
  notification_time_hour INTEGER DEFAULT 8,

  -- FSRS Customization (per-user in V1.1+)
  fsrs_target_retention REAL DEFAULT 0.9,       -- 90%
  fsrs_easy_bonus REAL DEFAULT 1.3,             -- Multiplier for "Easy" scores
  fsrs_hard_penalty REAL DEFAULT 0.6,           -- Multiplier for "Hard" scores

  -- Backup & Sync (V1.1+)
  auto_backup_enabled INTEGER DEFAULT 1,
  auto_backup_frequency TEXT DEFAULT 'weekly',  -- 'daily', 'weekly', 'monthly'
  cloud_sync_enabled INTEGER DEFAULT 0,         -- Disabled by default in V1.0

  -- Debug & Advanced
  enable_offline_mode_forced INTEGER DEFAULT 0, -- Force offline mode (for testing)
  enable_verbose_logging INTEGER DEFAULT 0,
  enable_developer_mode INTEGER DEFAULT 0,

  -- Sync Metadata
  id_sync_status TEXT DEFAULT 'local',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at_unix INTEGER NOT NULL,
  is_deleted INTEGER DEFAULT 0,

  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_settings_user_id ON settings(user_id);
CREATE INDEX idx_settings_sync_status ON settings(id_sync_status) WHERE is_deleted = 0;

-- ============================================================================
-- 10. sync_queue - Outbound Sync Queue (V1.1+ ONLY - NOT MVP)
-- ============================================================================
CREATE TABLE sync_queue (
  id TEXT PRIMARY KEY,                          -- UUIDv4

  -- Object Reference
  entity_type TEXT NOT NULL,                    -- 'users', 'decks', 'cards', 'reviews', 'audio_files'
  entity_id TEXT NOT NULL,
  operation TEXT NOT NULL,                      -- 'create', 'update', 'delete'

  -- Sync Data
  payload TEXT NOT NULL,                        -- JSON: serialized entity state
  sync_attempted_at TEXT,                       -- ISO8601 timestamp of last sync attempt
  sync_attempted_at_unix INTEGER,
  retry_count INTEGER DEFAULT 0,
  last_error TEXT,                              -- Error message from last sync attempt

  -- Status
  sync_status TEXT DEFAULT 'pending',           -- 'pending', 'syncing', 'synced', 'failed'
  created_at TEXT NOT NULL,
  created_at_unix INTEGER NOT NULL,
  updated_at TEXT NOT NULL,
  updated_at_unix INTEGER NOT NULL
);

CREATE INDEX idx_sync_queue_entity ON sync_queue(entity_type, entity_id);
CREATE INDEX idx_sync_queue_status ON sync_queue(sync_status) WHERE sync_status != 'synced';
CREATE INDEX idx_sync_queue_created_at ON sync_queue(created_at_unix ASC);

-- ============================================================================
-- 11. migrations - Schema Version Tracking
-- ============================================================================
CREATE TABLE migrations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  version_number INTEGER UNIQUE NOT NULL,       -- v001, v002, v003, etc.
  migration_name TEXT NOT NULL,
  applied_at TEXT NOT NULL,                     -- ISO8601 timestamp
  applied_at_unix INTEGER NOT NULL,
  status TEXT DEFAULT 'success',                -- 'success', 'rollback', 'pending'
  sql_checksum TEXT                             -- Hash of SQL for validation
);

CREATE INDEX idx_migrations_version ON migrations(version_number DESC);

-- ============================================================================
-- DEFAULT DATA - Pre-loaded Qaris (from DATABASE_SCHEMA.md)
-- ============================================================================
INSERT INTO qaris (id, name, name_ar, recitation_style, country, is_active, is_default, created_at, updated_at, created_at_unix, updated_at_unix)
VALUES 
  ('qari-001', 'Mishari Al-Ajamy', 'مشاري العفاسي', 'tajweed', 'Kuwait', 1, 1, datetime('now'), datetime('now'), unixepoch(), unixepoch()),
  ('qari-002', 'Abdul Basit', 'عبد الباسط', 'tarteel', 'Egypt', 1, 0, datetime('now'), datetime('now'), unixepoch(), unixepoch()),
  ('qari-003', 'Muhammad Ayyoub', 'محمد أيوب', 'memorization', 'Saudi Arabia', 1, 0, datetime('now'), datetime('now'), unixepoch(), unixepoch());

-- ============================================================================
-- MIGRATION RECORD
-- ============================================================================
INSERT INTO migrations (version_number, migration_name, applied_at, applied_at_unix, status)
VALUES (1, 'initial_schema', datetime('now'), unixepoch(), 'success');
