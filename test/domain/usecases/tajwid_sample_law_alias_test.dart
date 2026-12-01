import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

/// Audit Putaran 67: bahan anotasi sampel (`QFlowCorpus.tajwidItems`) memakai
/// label hukum `Ikhfa & Ghunnah` dan `Qalqalah Kubra` yang tidak ada di peta
/// kanonik. Tanpa alias, badge hukum tampil netral, chip kehilangan warna, dan
/// panduan baca hilang walau ayatnya tetap diwarnai. Test ini mengunci
/// konsistensi lintas modul antara label sampel, palet, dan konten belajar.
void main() {
  group('Sample Tajwid law aliases stay consistent with canonical laws', () {
    test(
      'every sample law resolves to a colored rule and learning content',
      () {
        for (final TajwidItem item in QFlowCorpus.tajwidItems) {
          final String law = item.law;
          expect(
            TajwidPalette.ruleForLaw(law),
            isNot(TajwidRule.none),
            reason: '$law harus punya warna palet',
          );
          expect(
            TajwidCatalog.summaryFor(law)?.trim(),
            isNotEmpty,
            reason: '$law harus punya ringkasan',
          );
          expect(
            TajwidCatalog.readingTipFor(law)?.trim(),
            isNotEmpty,
            reason: '$law harus punya panduan baca',
          );
        }
      },
    );

    test('compound and qalqalah labels map to the canonical variant', () {
      expect(TajwidPalette.ruleForLaw('Qalqalah Kubra'), TajwidRule.qalqalah);
      expect(TajwidPalette.ruleForLaw('Qalqalah Sughra'), TajwidRule.qalqalah);
      expect(TajwidPalette.ruleForLaw('Ikhfa & Ghunnah'), TajwidRule.ikhfa);

      expect(
        TajwidCatalog.summaryFor('Qalqalah Kubra'),
        TajwidCatalog.summaryFor('Qalqalah'),
      );
      expect(
        TajwidCatalog.readingTipFor('Qalqalah Kubra'),
        TajwidCatalog.readingTipFor('Qalqalah'),
      );
      expect(
        TajwidCatalog.summaryFor('Ikhfa & Ghunnah'),
        TajwidCatalog.summaryFor('Ikhfa'),
      );
      expect(
        TajwidCatalog.readingTipFor('Ikhfa & Ghunnah'),
        TajwidCatalog.readingTipFor('Ikhfa'),
      );
    });

    test('alias colors match the canonical colors in both themes', () {
      for (final ThemeData theme in <ThemeData>[
        QFlowTheme.light,
        QFlowTheme.dark,
      ]) {
        final ColorScheme scheme = theme.colorScheme;
        expect(
          TajwidPalette.colorForLaw(scheme, 'Qalqalah Kubra'),
          TajwidPalette.colorFor(scheme, TajwidRule.qalqalah),
        );
        expect(
          TajwidPalette.colorForLaw(scheme, 'Ikhfa & Ghunnah'),
          TajwidPalette.colorFor(scheme, TajwidRule.ikhfa),
        );
        expect(
          TajwidPalette.colorForLaw(scheme, 'Qalqalah Kubra'),
          isNot(scheme.onSurface),
        );
      }
    });

    test('unknown labels still fall back without inventing content', () {
      expect(TajwidPalette.ruleForLaw('Hukum Tidak Ada'), TajwidRule.none);
      expect(TajwidCatalog.summaryFor('Hukum Tidak Ada'), isNull);
      expect(TajwidCatalog.readingTipFor('Hukum Tidak Ada'), isNull);
    });
  });
}
