import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/waveform_entity.dart';
import 'package:q_flow/presentation/widgets/waveform_visualizer_widget.dart';

void main() {
  Widget makeTestable(Widget child) {
    return MaterialApp(
      home: Scaffold(body: Center(child: child)),
    );
  }

  WaveformEntity makeWaveform(List<double> peaks) {
    return WaveformEntity(
      id: 'w1',
      audioFileId: 'af1',
      peakHeights: peaks,
      peakAmplitude: peaks.isEmpty
          ? 0.0
          : peaks.reduce((a, b) => a > b ? a : b),
      computedAt: DateTime(2025),
      computedAtUnix: 1700000000,
    );
  }

  Finder paintersInside(WidgetTester tester) => find.descendant(
    of: find.byType(WaveformVisualizerWidget),
    matching: find.byType(CustomPaint),
  );

  group('WaveformVisualizerWidget', () {
    testWidgets('renders container even when waveform is null', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        makeTestable(
          const WaveformVisualizerWidget(
            waveform: null,
            duration: Duration(seconds: 10),
            currentPosition: Duration.zero,
            color: Colors.blue,
          ),
        ),
      );

      expect(find.byType(WaveformVisualizerWidget), findsOneWidget);
      expect(paintersInside(tester), findsOneWidget);
    });

    testWidgets('renders bars when waveform has data', (
      WidgetTester tester,
    ) async {
      final WaveformEntity waveform = makeWaveform(
        List<double>.generate(50, (i) => (i % 10) / 10.0),
      );

      await tester.pumpWidget(
        makeTestable(
          WaveformVisualizerWidget(
            waveform: waveform,
            duration: const Duration(seconds: 10),
            currentPosition: Duration.zero,
            color: Colors.green,
          ),
        ),
      );

      expect(find.byType(WaveformVisualizerWidget), findsOneWidget);
      expect(paintersInside(tester), findsOneWidget);
    });

    testWidgets('playhead position changes do not break rendering', (
      WidgetTester tester,
    ) async {
      final WaveformEntity waveform = makeWaveform(
        List<double>.generate(20, (i) => (i % 5) / 5.0),
      );

      Widget build(Duration pos) {
        return makeTestable(
          WaveformVisualizerWidget(
            waveform: waveform,
            duration: const Duration(seconds: 10),
            currentPosition: pos,
            color: Colors.red,
          ),
        );
      }

      await tester.pumpWidget(build(Duration.zero));
      expect(paintersInside(tester), findsOneWidget);

      await tester.pumpWidget(build(const Duration(seconds: 5)));
      expect(paintersInside(tester), findsOneWidget);

      await tester.pumpWidget(build(const Duration(seconds: 15)));
      expect(paintersInside(tester), findsOneWidget);
    });

    testWidgets('renders without crashing when peaks list is empty', (
      WidgetTester tester,
    ) async {
      final WaveformEntity waveform = makeWaveform(<double>[]);

      await tester.pumpWidget(
        makeTestable(
          WaveformVisualizerWidget(
            waveform: waveform,
            duration: const Duration(seconds: 10),
            currentPosition: Duration.zero,
            color: Colors.orange,
          ),
        ),
      );

      expect(paintersInside(tester), findsOneWidget);
    });

    testWidgets('height parameter is applied to the outer SizedBox', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        makeTestable(
          const WaveformVisualizerWidget(
            waveform: null,
            duration: Duration.zero,
            currentPosition: Duration.zero,
            color: Colors.blue,
            height: 100,
          ),
        ),
      );

      final Finder sizedBox = find.descendant(
        of: find.byType(WaveformVisualizerWidget),
        matching: find.byType(SizedBox),
      );
      final SizedBox box = tester.widget<SizedBox>(sizedBox.first);
      expect(box.height, 100);
    });
  });
}
