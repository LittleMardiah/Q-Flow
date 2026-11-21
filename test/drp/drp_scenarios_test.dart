import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'drp_scenarios.dart';

/// Framework emergence validation for the DRP scenario suite.
///
/// This is NOT the Week 7 full drill execution. It only proves the framework
/// is correctly wired: the 12 canonical scenarios are registered with
/// complete metadata and the three infrastructure simulation helpers behave
/// deterministically against isolated temporary files/directories.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('drp_framework_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DRP scenario registry', () {
    test('registers exactly the 12 canonical scenarios from DRP.md §3.1', () {
      expect(drpScenarios, hasLength(12));
    });

    test('scenario IDs are unique', () {
      final Set<String> ids = drpScenarios.map((s) => s.id).toSet();
      expect(ids, hasLength(drpScenarios.length));
    });

    test('every scenario has complete metadata', () {
      for (final DrpScenario s in drpScenarios) {
        expect(s.name.trim(), isNotEmpty, reason: '${s.id} name');
        expect(s.priority, anyOf('P0', 'P1'), reason: '${s.id} priority');
        expect(s.severity, isNotEmpty, reason: '${s.id} severity');
        expect(s.recovery.trim(), isNotEmpty, reason: '${s.id} recovery');
        expect(s.rootCause.trim(), isNotEmpty, reason: '${s.id} rootCause');
        expect(s.detectionSignals, isNotEmpty, reason: '${s.id} signals');
      }
    });

    test('DRP.md §3.1 matrix is fully covered', () {
      const List<String> drpNames = [
        'SQLite Database Corruption',
        'Accidental Full Data Deletion',
        'Device Storage Full',
        'FSRS Schema Mismatch / Migration Failure',
        'Audio File Corruption (User Recording)',
        'WAL File Corruption',
        'Memory Leak in Audio Processing',
        'App Crash on Large Dataset (2000+ cards)',
        'Incorrect Soft-Delete Flag Corruption',
        'Device Tier Misconfiguration (PRAGMA Mismatch)',
        'Qari Reference Audio Missing',
        'Settings Table Corruption',
      ];
      final Set<String> registered = drpScenarios.map((s) => s.name).toSet();
      for (final String name in drpNames) {
        expect(registered, contains(name), reason: 'missing $name');
      }
    });

    test('P0 scenarios are identifiable', () {
      final Iterable<DrpScenario> p0 = drpScenarios.where((s) => s.isP0);
      expect(
        p0.map((s) => s.id),
        containsAll(<String>['DRP-01', 'DRP-02', 'DRP-04', 'DRP-06', 'DRP-09']),
      );
    });

    test(
      'withResult produces an executed copy without mutating the source',
      () {
        final DrpScenario source = drpScenarios.first;
        final DrpScenario withExecutedFlag = source.withResult(
          DrpResult(scenarioId: 'DRP-01', passed: true, notes: 'ok'),
        );
        expect(source.executed, isFalse);
        expect(withExecutedFlag.executed, isTrue);
      },
    );
  });

  group('DRP-01 database corruption simulator', () {
    test('overwrites the head of the target file with garbage', () async {
      final File dbFile = File('${tempDir.path}/qflow_drp01.db');
      await dbFile.writeAsBytes(List<int>.filled(8192, 0x55));

      await DrpSimulator.corruptDatabaseFile(dbFile, garbageBytes: 1024);

      final List<int> bytes = await dbFile.readAsBytes();
      expect(bytes.length, 1024, reason: 'file truncated to garbage length');
      expect(
        bytes.any((b) => b != 0x55),
        isTrue,
        reason: 'content overwritten',
      );
    });

    test('throws when target database file is missing', () async {
      final File missing = File('${tempDir.path}/does_not_exist.db');
      expect(
        () => DrpSimulator.corruptDatabaseFile(missing),
        throwsA(isA<DrpSimulationException>()),
      );
    });
  });

  group('DRP-06 WAL lock/corruption simulator', () {
    test(
      'simulateWalLock creates -wal, -shm and .lockfile artifacts',
      () async {
        final File dbFile = File('${tempDir.path}/qflow_drp06.db');

        await DrpSimulator.simulateWalLock(dbFile);

        expect(await File('${dbFile.path}-wal').exists(), isTrue);
        expect(await File('${dbFile.path}-shm').exists(), isTrue);
        expect(await File('${dbFile.path}.lockfile').exists(), isTrue);
      },
    );
  });

  group('DRP-03 storage full simulator', () {
    test('claims space until quota cap, then flags storage full', () async {
      final Directory dataDir = Directory('${tempDir.path}/data');
      await DrpSimulator.simulateStorageFull(dataDir, 32, 128);
      await DrpSimulator.simulateStorageFull(dataDir, 64, 128);

      expect(
        () => DrpSimulator.simulateStorageFull(dataDir, 64, 128),
        throwsA(isA<DrpSimulationException>()),
      );
    });

    test('is deterministic across runs (sentinel persists quota)', () async {
      final Directory dataDir = Directory('${tempDir.path}/quota');
      await DrpSimulator.simulateStorageFull(dataDir, 50, 100);
      expect(
        () => DrpSimulator.simulateStorageFull(dataDir, 75, 100),
        throwsA(isA<DrpSimulationException>()),
      );
    });
  });
}
