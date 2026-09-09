import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:q_flow/presentation/widgets/recording_widget.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

/// Widget tests untuk RecordingWidget.
///
/// Plugin record tidak tersedia pada host test, jadi RecordPlatform.instance
/// diganti dengan [_FakeRecordPlatform] (subclass RecordPlatform) dan
/// path_provider di-mock via method channel. Tidak membaca pub cache / code
/// plugin; hanya memakai API publik yang diketahui.
///
/// POLA async: operasi dart:io (dir.create) hanya selesai di real-event-loop,
/// sehingga TAP + pump + delay dijalankan di dalam `tester.runAsync`.
void main() {
  Future<Directory> mockPathProvider(WidgetTester tester) async {
    late Directory tmp;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('qf_rec_');
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        if (Directory(tmp.path).existsSync()) {
          await Directory(tmp.path).delete(recursive: true);
        }
      });
    });
    const MethodChannel channel =
        MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (MethodCall call) async => tmp.path,
    );
    return tmp;
  }

  Future<void> tapInRunAsync(
    WidgetTester tester,
    Finder finder, {
    Duration dwell = const Duration(milliseconds: 300),
  }) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await tester.pump();
      await Future<void>.delayed(dwell);
      await tester.pump();
    });
  }

  Widget wrap({ValueChanged<String>? onRecordingComplete}) {
    return MaterialApp(
      home: Scaffold(
        body: RecordingWidget(
          cardId: 'card-001',
          onRecordingComplete: onRecordingComplete,
        ),
      ),
    );
  }

  testWidgets('RecordingWidget shows Start button initially', (tester) async {
    await mockPathProvider(tester);
    RecordPlatform.instance = _FakeRecordPlatform();
    await tester.pumpWidget(wrap());

    expect(find.text('Tap to start'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.byTooltip('Start Recording'), findsOneWidget);
    expect(find.byIcon(Icons.fiber_manual_record), findsOneWidget);
  });

  testWidgets('RecordingWidget shows timer when recording', (tester) async {
    await mockPathProvider(tester);
    RecordPlatform.instance = _FakeRecordPlatform();
    await tester.pumpWidget(wrap());

    await tapInRunAsync(tester, find.byTooltip('Start Recording'));

    expect(find.text('Recording…'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.byTooltip('Stop Recording'), findsOneWidget);
    expect(find.byIcon(Icons.stop_circle), findsOneWidget);
  });

  testWidgets('RecordingWidget stops, reports completed path via callback',
      (tester) async {
    final Directory tmp = await mockPathProvider(tester);
    final String recPath = p.join(tmp.path, 'rec.aac');
    File(recPath).writeAsBytesSync(<int>[1, 2, 3]);
    RecordPlatform.instance = _FakeRecordPlatform(stopPath: recPath);

    String? completedPath;
    await tester.pumpWidget(wrap(onRecordingComplete: (String path) {
      completedPath = path;
    }));

    await tapInRunAsync(tester, find.byTooltip('Start Recording'));
    expect(find.text('Recording…'), findsOneWidget);

    await tapInRunAsync(tester, find.byTooltip('Stop Recording'));

    expect(completedPath, recPath);
    expect(find.text('Tap to start'), findsOneWidget);
  });
}

class _FakeRecordPlatform extends RecordPlatform {
  _FakeRecordPlatform({this.stopPath});

  final String? stopPath;

  @override
  Future<void> create(String recorderId) async {}

  @override
  Future<void> start(
    String recorderId,
    RecordConfig config, {
    required String path,
  }) async {}

  @override
  Future<void> pause(String recorderId) async {}

  @override
  Future<String?> stop(String recorderId) async => stopPath;

  @override
  Future<void> resume(String recorderId) async {}

  @override
  Future<void> cancel(String recorderId) async {}

  @override
  Future<bool> isRecording(String recorderId) async => false;

  @override
  Future<bool> hasPermission(String recorderId) async => true;

  @override
  Future<bool> isPaused(String recorderId) async => false;

  @override
  Future<bool> isEncoderSupported(
    String recorderId,
    AudioEncoder encoder,
  ) async =>
      true;

  @override
  Future<Amplitude> getAmplitude(String recorderId) async =>
      Amplitude(current: 0, max: 0);

  @override
  Future<void> dispose(String recorderId) async {}

  @override
  Future<Stream<void>> getRecordStream() async => const Stream<void>.empty();

  @override
  Stream<RecordState> onStateChanged(String recorderId) =>
      const Stream<RecordState>.empty();

  @override
  Future<List<InputDevice>> listInputDevices(String recorderId) async =>
      <InputDevice>[];
}