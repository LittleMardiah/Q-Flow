import 'dart:math';

import '../entities/qflow_content.dart';

/// Satu soal latihan: tampilkan kata Arab, pilih arti Indonesia yang tepat.
///
/// Opsi selalu berisi target dan tiga pengecoh unik. Pengecoh diambil dari
/// kategori yang sama lebih dulu agar soal tetap menantang, lalu dari seluruh
/// korpus bila kategori tidak cukup.
class VocabularyQuizQuestion {
  final VocabularyItem target;
  final List<VocabularyItem> options;

  const VocabularyQuizQuestion({required this.target, required this.options});

  int get correctIndex {
    final int index = options.indexWhere(
      (VocabularyItem item) => item.id == target.id,
    );
    if (index < 0) {
      throw StateError('Target ${target.id} tidak ada pada opsi soal.');
    }
    return index;
  }
}

class VocabularyQuizAnswer {
  final VocabularyQuizQuestion question;
  final VocabularyItem selected;
  final bool isCorrect;

  const VocabularyQuizAnswer({
    required this.question,
    required this.selected,
    required this.isCorrect,
  });
}

/// Sesi latihan ringan tanpa I/O. Seluruh state ada di memori; pemanggil yang
/// menyimpan skor ke repository agar progres ikut terlihat di Home/Stats.
class VocabularyQuizSession {
  static const int defaultQuestionCount = 8;
  static const int optionCount = 4;

  final List<VocabularyQuizQuestion> questions;
  final List<VocabularyItem> pool;
  final Random _random;

  int _index = 0;
  int _correctCount = 0;
  bool _answered = false;
  final List<VocabularyItem> _missed = <VocabularyItem>[];

  VocabularyQuizSession._(this.questions, this.pool, this._random);

  factory VocabularyQuizSession.build({
    required List<VocabularyItem> targets,
    required List<VocabularyItem> pool,
    int maxQuestions = defaultQuestionCount,
    Random? random,
  }) {
    if (maxQuestions < 1) {
      throw ArgumentError.value(maxQuestions, 'maxQuestions', 'Minimal 1.');
    }
    final List<VocabularyItem> uniquePool = _uniqueById(pool);
    if (uniquePool.length < optionCount) {
      throw ArgumentError.value(
        pool.length,
        'pool',
        'Butuh minimal $optionCount kata unik untuk pilihan ganda.',
      );
    }
    final List<VocabularyItem> uniqueTargets = _uniqueById(targets);
    if (uniqueTargets.isEmpty) {
      throw ArgumentError.value(
        targets,
        'targets',
        'Target tidak boleh kosong.',
      );
    }
    final Random rng = random ?? Random();
    uniqueTargets.shuffle(rng);
    final List<VocabularyItem> selectedTargets = uniqueTargets
        .take(min(maxQuestions, uniqueTargets.length))
        .toList(growable: false);

    final List<VocabularyQuizQuestion> questions = <VocabularyQuizQuestion>[];
    for (final VocabularyItem target in selectedTargets) {
      final List<VocabularyItem> sameCategory =
          uniquePool
              .where(
                (VocabularyItem item) =>
                    item.id != target.id && item.category == target.category,
              )
              .toList()
            ..shuffle(rng);
      final List<VocabularyItem> distractors = sameCategory
          .take(optionCount - 1)
          .toList();
      if (distractors.length < optionCount - 1) {
        final List<VocabularyItem> fallback =
            uniquePool
                .where(
                  (VocabularyItem item) =>
                      item.id != target.id &&
                      !distractors.any(
                        (VocabularyItem chosen) => chosen.id == item.id,
                      ),
                )
                .toList()
              ..shuffle(rng);
        distractors.addAll(fallback.take(optionCount - 1 - distractors.length));
      }
      final List<VocabularyItem> options = <VocabularyItem>[
        target,
        ...distractors,
      ]..shuffle(rng);
      questions.add(VocabularyQuizQuestion(target: target, options: options));
    }

    return VocabularyQuizSession._(
      List<VocabularyQuizQuestion>.unmodifiable(questions),
      List<VocabularyItem>.unmodifiable(uniquePool),
      rng,
    );
  }

  int get index => _index;
  int get total => questions.length;
  int get correctCount => _correctCount;
  int get answeredCount => _index + (_answered ? 1 : 0);
  bool get isFinished => _index >= questions.length;
  bool get hasAnsweredCurrent => _answered;
  List<VocabularyItem> get missed => List<VocabularyItem>.unmodifiable(_missed);

  VocabularyQuizQuestion get current {
    if (isFinished) {
      throw StateError('Sesi sudah selesai.');
    }
    return questions[_index];
  }

  /// Menilai satu opsi. `null` berarti soal ini sudah dijawab atau indeks tidak
  /// valid, sehingga UI tidak dapat mencatat skor ganda.
  VocabularyQuizAnswer? answer(int optionIndex) {
    if (isFinished || _answered) {
      return null;
    }
    if (optionIndex < 0 || optionIndex >= current.options.length) {
      return null;
    }
    final VocabularyItem selected = current.options[optionIndex];
    final bool isCorrect = selected.id == current.target.id;
    _answered = true;
    if (isCorrect) {
      _correctCount++;
    } else {
      _missed.add(current.target);
    }
    return VocabularyQuizAnswer(
      question: current,
      selected: selected,
      isCorrect: isCorrect,
    );
  }

  void next() {
    if (isFinished || !_answered) {
      return;
    }
    _index++;
    _answered = false;
  }

  /// Sesi baru hanya berisi kata yang salah pada sesi ini. Pengecoh tetap
  /// diambil dari pool yang sama agar opsi tidak berkurang.
  VocabularyQuizSession restartMissed() {
    return VocabularyQuizSession.build(
      targets: _missed,
      pool: pool,
      maxQuestions: max(1, _missed.length),
      random: _random,
    );
  }

  static List<VocabularyItem> _uniqueById(List<VocabularyItem> items) {
    final Set<String> seen = <String>{};
    return <VocabularyItem>[
      for (final VocabularyItem item in items)
        if (seen.add(item.id)) item,
    ];
  }
}
