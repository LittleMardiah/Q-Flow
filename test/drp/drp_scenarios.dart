import 'dart:io';

/// DISASTER RECOVERY SCENARIO TESTING FRAMEWORK (Phase 5, Week 6, Day 5).
///
/// Framework only — full scenario execution happens in Week 7 (DRP drill
/// week). This file provides:
///   1. The canonical 12 DRP scenarios (from docs/DRP.md section 3.1,
///      enriched with the ROADMAP FASE 5 Day 5 matrix).
///   2. Reusable simulation helpers for the three infrastructure-level
///      failures a test harness can reproduce deterministically:
///      database corruption, WAL lock, storage full.
///
/// The framework does NOT touch the real development database. Every
/// helper operates on a caller-supplied File/Directory so Week 7 drills can
/// build isolated database instances per scenario.

enum DrpCategory {
  database,
  sync,
  audio,
  cache,
  state,
  storage,
  config,
  memory,
}

class DrpScenario {
  final String id;
  final String name;
  final DrpCategory category;
  final String severity;
  final String priority;
  final String recovery;
  final String rootCause;
  final List<String> detectionSignals;
  final bool executed;

  const DrpScenario({
    required this.id,
    required this.name,
    required this.category,
    required this.severity,
    required this.priority,
    required this.recovery,
    required this.rootCause,
    required this.detectionSignals,
    this.executed = false,
  });

  bool get isP0 => priority == 'P0';

  /// Week 7 drill result record; assigned from `DrpResult`, never mutated
  /// here (keeps the scenario description immutable).
  DrpScenario withResult(DrpResult result) => DrpScenario(
    id: id,
    name: name,
    category: category,
    severity: severity,
    priority: priority,
    recovery: recovery,
    rootCause: rootCause,
    detectionSignals: detectionSignals,
    executed: result.passed,
  );
}

class DrpResult {
  final String scenarioId;
  final bool passed;
  final String notes;
  final DateTime runAt;

  DrpResult({
    required this.scenarioId,
    required this.passed,
    required this.notes,
  }) : runAt = DateTime.now();
}

/// Canonical 12 DRP scenarios — source: docs/DRP.md §3.1 (severity, RTO/RPO,
/// impact) combined with ROADMAP FASE 5 Day 5 matrix (category, priority,
/// recovery).
const List<DrpScenario> drpScenarios = <DrpScenario>[
  DrpScenario(
    id: 'DRP-01',
    name: 'SQLite Database Corruption',
    category: DrpCategory.database,
    severity: 'CRITICAL',
    priority: 'P0',
    recovery:
        'Re-init database + acceptance of data loss (restore from '
        'backup when available)',
    rootCause:
        'App/device crash mid-write, power loss during transaction, '
        'corrupted WAL file, memory corruption',
    detectionSignals: [
      'PRAGMA integrity_check returns errors',
      'database file size anomaly',
      'core tables (cards/reviews/decks) unreadable',
    ],
  ),
  DrpScenario(
    id: 'DRP-02',
    name: 'Accidental Full Data Deletion',
    category: DrpCategory.database,
    severity: 'CRITICAL',
    priority: 'P0',
    recovery:
        'Restore from user backup (exported deck JSON); warn user on '
        'empty-store detection',
    rootCause:
        'Uninstall, device wipe, manual database deletion, failed '
        'app update',
    detectionSignals: [
      'zero active decks/cards after launch',
      'first_run_completed flag reset unexpectedly',
    ],
  ),
  DrpScenario(
    id: 'DRP-03',
    name: 'Device Storage Full',
    category: DrpCategory.storage,
    severity: 'HIGH',
    priority: 'P1',
    recovery:
        'Graceful message + suggest cleanup (free space before writing '
        'DB or recording audio)',
    rootCause:
        'Large audio files (qari reference, user recordings), system '
        'files, disk filling up',
    detectionSignals: [
      'write to database hangs / throws SQLITE_FULL',
      'audio recording fails to finalize',
    ],
  ),
  DrpScenario(
    id: 'DRP-04',
    name: 'FSRS Schema Mismatch / Migration Failure',
    category: DrpCategory.database,
    severity: 'HIGH',
    priority: 'P0',
    recovery:
        'Resolve via versioned migration runner; re-seed FSRS columns '
        'from defaults',
    rootCause:
        'Incomplete migration during app update, corrupted '
        'schema_migrations table, manual DB manipulation',
    detectionSignals: [
      'cards show NaN stability',
      'interval calculation fails / review scoring broken',
    ],
  ),
  DrpScenario(
    id: 'DRP-05',
    name: 'Audio File Corruption (User Recording)',
    category: DrpCategory.audio,
    severity: 'HIGH',
    priority: 'P1',
    recovery: 'Skip playback, log warning, allow re-record',
    rootCause:
        'Incomplete write on crash, corrupted filesystem, audio codec '
        'issue',
    detectionSignals: ['.aac recording unplayable', 'waveform cannot render'],
  ),
  DrpScenario(
    id: 'DRP-06',
    name: 'WAL File Corruption',
    category: DrpCategory.database,
    severity: 'HIGH',
    priority: 'P0',
    recovery:
        'Retry with exponential backoff; if lock persists, checkpoint '
        'or reset WAL (restore per DRP.md SCENARIO 6)',
    rootCause:
        'Abrupt process termination during checkpoint, memory '
        'corruption, filesystem corruption',
    detectionSignals: [
      'SQLITE_CANTOPEN / SQLITE_BUSY on read',
      'database appears frozen (read/write hangs)',
    ],
  ),
  DrpScenario(
    id: 'DRP-07',
    name: 'Memory Leak in Audio Processing',
    category: DrpCategory.memory,
    severity: 'MEDIUM',
    priority: 'P1',
    recovery:
        'Cap playback buffers, release waveform samples; crash-'
        'recovery on relaunch',
    rootCause: 'Unreleased audio buffers, long waveforms held in memory',
    detectionSignals: [
      'memory grows during repeated playback',
      'app crashes during playback on T3 devices',
    ],
  ),
  DrpScenario(
    id: 'DRP-08',
    name: 'App Crash on Large Dataset (2000+ cards)',
    category: DrpCategory.memory,
    severity: 'MEDIUM',
    priority: 'P1',
    recovery: 'Paginate due-card queries, batch FSRS updates in chunks',
    rootCause: 'Whole-table scans, unbounded in-memory card lists',
    detectionSignals: [
      'query latency spikes >40ms on budget devices',
      'OOM on review queue build with 2000+ cards',
    ],
  ),
  DrpScenario(
    id: 'DRP-09',
    name: 'Incorrect Soft-Delete Flag Corruption',
    category: DrpCategory.state,
    severity: 'MEDIUM',
    priority: 'P0',
    recovery: 'Review state half-written -> isolate pending review, re-apply',
    rootCause: 'Crash mid-update of is_deleted / review columns',
    detectionSignals: [
      'cards marked deleted appear lost',
      'review marked complete but FSRS columns unchanged',
    ],
  ),
  DrpScenario(
    id: 'DRP-10',
    name: 'Device Tier Misconfiguration (PRAGMA Mismatch)',
    category: DrpCategory.config,
    severity: 'LOW',
    priority: 'P1',
    recovery: 'Reset tier detection on next launch (applyPragma per tier)',
    rootCause: 'Incorrect device_info heuristic, stale tier cache',
    detectionSignals: [
      'PRAGMA settings do not match expected tier',
      'suboptimal performance (no WAL / wrong cache size)',
    ],
  ),
  DrpScenario(
    id: 'DRP-11',
    name: 'Qari Reference Audio Missing',
    category: DrpCategory.audio,
    severity: 'LOW',
    priority: 'P1',
    recovery: 'Skip playback + log warning; text matching still works',
    rootCause:
        'Asset moved/deleted, local_storage_path stale, seed data '
        'incomplete',
    detectionSignals: [
      'reference audio cannot be located on disk',
      'playback button disabled on review card',
    ],
  ),
  DrpScenario(
    id: 'DRP-12',
    name: 'Settings Table Corruption',
    category: DrpCategory.config,
    severity: 'LOW',
    priority: 'P1',
    recovery: 'Reset to defaults + keep backup of settings row',
    rootCause: 'Partial write, manual DB manipulation, corrupted settings row',
    detectionSignals: [
      'user preferences reset unexpectedly',
      'language/theme/FSRS settings throw on read',
    ],
  ),
];

/// Thrown by simulation helpers when a scenario is fully activated.
class DrpSimulationException implements Exception {
  final String scenarioId;
  final String message;

  const DrpSimulationException(this.scenarioId, this.message);

  @override
  String toString() => 'DrpSimulationException($scenarioId): $message';
}

/// Helpers to deterministically reproduce infrastructure-level failures.
///
/// All helpers require an explicit [File]/[Directory] so Week 7 drills run
/// against isolated instances, never the dev/release database.
abstract class DrpSimulator {
  static const int _defaultGarbageBytes = 4096;

  /// SCENARIO 1 (DRP-01): corrupt a database file by overwriting its first
  /// [garbageBytes] with random bytes — mirrors a pranked mid-write crash.
  static Future<void> corruptDatabaseFile(
    File dbFile, {
    int garbageBytes = _defaultGarbageBytes,
  }) async {
    if (!await dbFile.exists()) {
      throw DrpSimulationException(
        'DRP-01',
        'database file does not exist: ${dbFile.path}',
      );
    }
    // FileMode.write (bukan append): mode append pada sebagian filesystem
    // menulis di akhir file sehingga truncate(0) lalu write menghasilkan
    // ukuran lama + garbage (ditemukan di audit 2026-11-20).
    final RandomAccessFile raf = await dbFile.open(mode: FileMode.write);
    await raf.writeFrom(
      List<int>.generate(garbageBytes, (_) => _pseudoRandomByte()),
    );
    await raf.close();
  }

  /// SCENARIO 6 (DRP-06): corrupt the `-wal` companion of [dbFile] by
  /// overwriting it with garbage.
  static Future<void> corruptWalFile(File dbFile) async {
    final File wal = File('${dbFile.path}-wal');
    if (!await wal.exists()) {
      throw DrpSimulationException(
        'DRP-06',
        'WAL file does not exist: ${wal.path}',
      );
    }
    final RandomAccessFile raf = await wal.open(mode: FileMode.write);
    await raf.writeFrom(
      List<int>.generate(_defaultGarbageBytes, (_) => _pseudoRandomByte()),
    );
    await raf.close();
  }

  /// SCENARIO 6 (DRP-06): simulate a held WAL lock by creating a stale
  /// `-wal` / `-shm` pair (as after an abrupt termination) plus a `.lock`
  /// marker. Does NOT open the database.
  static Future<void> simulateWalLock(File dbFile) async {
    final File wal = File('${dbFile.path}-wal');
    final File shm = File('${dbFile.path}-shm');
    final File lock = File('${dbFile.path}.lockfile');
    await wal.writeAsBytes(List<int>.generate(512, (_) => 0x00));
    await shm.writeAsBytes(List<int>.generate(32, (_) => 0x00));
    await lock.writeAsString('drp-lock-simulation\n');
    if (!await wal.exists() || !await shm.exists() || !await lock.exists()) {
      throw DrpSimulationException(
        'DRP-06',
        'failed to create WAL lock artifacts',
      );
    }
  }

  /// SCENARIO 3 (DRP-03): probe approximate free space (best-effort; use
  /// [simulateStorageFull] for deterministic tests).
  ///
  /// dart:io tidak menyediakan API free-space; implementasi lama keliru
  /// mengembalikan ukuran direktori sebagai "free space". Audit 2026-11-20:
  /// helper ini belum didukung dan selalu mengembalikan -1 (unknown) agar
  /// tidak memberi angka palsu. Gunakan [simulateStorageFull] untuk uji
  /// deterministik, atau platform channel bila angka riil dibutuhkan.
  static Future<int> freeSpaceBytes(Directory dir) async {
    try {
      final FileStat stat = await dir.stat();
      if (stat.type != FileSystemEntityType.directory) return -1;
    } catch (_) {
      return -1;
    }
    return -1;
  }

  /// SCENARIO 3 (DRP-03): deterministic storage-full simulation. Claims
  /// [claimBytes] inside [dir] until the tracked [capBytes] quota is
  /// exhausted; once the cap is hit, every further claim throws
  /// [DrpSimulationException] (SQLITE_FULL equivalent). Safe: uses a small
  /// temp directory, never the real storage.
  static Future<void> simulateStorageFull(
    Directory dir,
    int claimBytes,
    int capBytes,
  ) async {
    await dir.create(recursive: true);

    final File sentinel = File('${dir.path}/.drp_full_sentinel');
    int claimed = 0;
    if (await sentinel.exists()) {
      claimed = int.tryParse(await sentinel.readAsString()) ?? 0;
    }

    final int after = claimed + claimBytes;
    if (after > capBytes) {
      await sentinel.writeAsString('$after');
      throw DrpSimulationException(
        'DRP-03',
        'storage full: claimed $after/$capBytes bytes '
            '(SQLITE_FULL equivalent)',
      );
    }

    await sentinel.writeAsString('$after');
  }

  static int _pseudoRandomByte() {
    // Deterministic pseudo-random (LCG) so corruption is reproducible.
    _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
    return (_seed >> 16) & 0xff;
  }

  static int _seed = 0xdeadbeef;
}
