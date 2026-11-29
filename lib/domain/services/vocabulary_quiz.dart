import 'dart:math';

import '../entities/qflow_content.dart';

/// Jenis soal pada Deck Vocabulary. Dua mode pertama mempertahankan alur
/// arah Arab<->arti yang lama; mode akar dan makna kalimat menambah latihan
/// konteks tanpa membuat sesi/penyimpanan baru.
enum VocabularyQuizMode { wordToMeaning, meaningToWord, root, sentenceMeaning }

extension VocabularyQuizModeCopy on VocabularyQuizMode {
  String get label {
    switch (this) {
      case VocabularyQuizMode.wordToMeaning:
        return 'Arab → arti';
      case VocabularyQuizMode.meaningToWord:
        return 'Arti → Arab';
      case VocabularyQuizMode.root:
        return 'Akar kata';
      case VocabularyQuizMode.sentenceMeaning:
        return 'Makna kalimat';
    }
  }

  String get title {
    switch (this) {
      case VocabularyQuizMode.wordToMeaning:
        return 'Uji ingatan arti';
      case VocabularyQuizMode.meaningToWord:
        return 'Uji ingatan kata';
      case VocabularyQuizMode.root:
        return 'Tebak akar kata';
      case VocabularyQuizMode.sentenceMeaning:
        return 'Makna dalam kalimat';
    }
  }

  String get promptLabel {
    switch (this) {
      case VocabularyQuizMode.wordToMeaning:
        return 'Apa arti kata Arab berikut?';
      case VocabularyQuizMode.meaningToWord:
        return 'Kata Arab apa untuk arti berikut?';
      case VocabularyQuizMode.root:
        return 'Tentukan akar kata (3–4 huruf) dari kata berikut';
      case VocabularyQuizMode.sentenceMeaning:
        return 'Apa makna kata yang disorot dalam kalimat berikut?';
    }
  }

  String get startHint {
    switch (this) {
      case VocabularyQuizMode.wordToMeaning:
      case VocabularyQuizMode.meaningToWord:
        return 'Uji ingatan dengan pilihan ganda';
      case VocabularyQuizMode.root:
        return 'Latih akar kata 3–4 huruf';
      case VocabularyQuizMode.sentenceMeaning:
        return 'Latih makna kata dari contoh kalimat';
    }
  }
}

/// Satu soal latihan. [options] selalu berisi target dan tiga pengecoh unik.
/// Pada mode akar, keunikan diukur dari akar kata sehingga empat opsi tidak
/// pernah menampilkan akar yang sama.
class VocabularyQuizQuestion {
  final VocabularyQuizMode mode;
  final VocabularyItem target;
  final List<VocabularyItem> options;

  const VocabularyQuizQuestion({
    required this.mode,
    required this.target,
    required this.options,
  });

  int get correctIndex {
    final int index = options.indexWhere(
      (VocabularyItem item) => item.id == target.id,
    );
    if (index < 0) {
      throw StateError('Target ${target.id} tidak ada pada opsi soal.');
    }
    return index;
  }

  String get promptText {
    switch (mode) {
      case VocabularyQuizMode.wordToMeaning:
      case VocabularyQuizMode.root:
        return target.arabic;
      case VocabularyQuizMode.meaningToWord:
        return target.word;
      case VocabularyQuizMode.sentenceMeaning:
        return target.exampleArabic;
    }
  }

  bool get promptIsArabic => mode != VocabularyQuizMode.meaningToWord;

  bool get optionsShowArabic => mode == VocabularyQuizMode.meaningToWord;

  String optionLabel(VocabularyItem item) {
    switch (mode) {
      case VocabularyQuizMode.root:
        return item.root;
      case VocabularyQuizMode.meaningToWord:
        return item.arabic;
      case VocabularyQuizMode.wordToMeaning:
      case VocabularyQuizMode.sentenceMeaning:
        return item.word;
    }
  }

  String get correctAnswerLabel => optionLabel(target);

  bool isCorrectSelection(VocabularyItem item) {
    if (mode == VocabularyQuizMode.root) {
      return _rootKey(item.root) == _rootKey(target.root);
    }
    return item.id == target.id;
  }

  static String _rootKey(String root) {
    return root.replaceAll(RegExp(r'\s+'), ' ').trim();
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

  String get selectedLabel => question.optionLabel(selected);
}

/// Sesi latihan ringan tanpa I/O. Seluruh state ada di memori; pemanggil yang
/// menyimpan skor ke repository agar progres ikut terlihat di Home/Stats.
class VocabularyQuizSession {
  static const int defaultQuestionCount = 8;
  static const int optionCount = 4;

  final List<VocabularyQuizQuestion> questions;
  final List<VocabularyItem> pool;
  final VocabularyQuizMode mode;

  /// Seed awal bila sesi dibangun dengan seed eksplisit. UI dapat memberikannya
  /// agar urutan soal dan opsi dapat direproduksi di test/dukungan.
  final int? seed;

  int _index = 0;
  int _correctCount = 0;
  bool _answered = false;
  final List<VocabularyItem> _missed = <VocabularyItem>[];
  final List<VocabularyQuizAnswer> _answers = <VocabularyQuizAnswer>[];

  VocabularyQuizSession._(this.questions, this.pool, this.mode, this.seed);

  factory VocabularyQuizSession.build({
    required List<VocabularyItem> targets,
    required List<VocabularyItem> pool,
    VocabularyQuizMode mode = VocabularyQuizMode.wordToMeaning,
    int maxQuestions = defaultQuestionCount,
    Random? random,
    int? seed,
  }) {
    if (maxQuestions < 1) {
      throw ArgumentError.value(maxQuestions, 'maxQuestions', 'Minimal 1.');
    }
    if (random != null && seed != null) {
      throw ArgumentError(
        'Pilih salah satu: random atau seed, bukan keduanya.',
      );
    }
    final List<VocabularyItem> uniquePool = _uniqueById(
      mode == VocabularyQuizMode.root
          ? pool.where((VocabularyItem item) => item.hasRoot).toList()
          : pool,
    );
    if (_uniqueOptionKeys(uniquePool, mode).length < optionCount) {
      throw ArgumentError.value(
        pool.length,
        'pool',
        mode == VocabularyQuizMode.root
            ? 'Butuh minimal $optionCount akar kata unik untuk pilihan ganda.'
            : 'Butuh minimal $optionCount kata unik untuk pilihan ganda.',
      );
    }
    final List<VocabularyItem> uniqueTargets = _uniqueById(
      mode == VocabularyQuizMode.root
          ? targets.where((VocabularyItem item) => item.hasRoot).toList()
          : targets,
    );
    if (uniqueTargets.isEmpty) {
      throw ArgumentError.value(
        targets,
        'targets',
        mode == VocabularyQuizMode.root
            ? 'Target tidak memiliki akar kata.'
            : 'Target tidak boleh kosong.',
      );
    }
    final Random rng = random ?? (seed == null ? Random() : Random(seed));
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
                    !_sameOption(item, target, mode) &&
                    item.category == target.category,
              )
              .toList()
            ..shuffle(rng);
      final List<VocabularyItem> distractors = <VocabularyItem>[];
      for (final VocabularyItem candidate in sameCategory) {
        if (_optionKey(candidate, mode) == _optionKey(target, mode) ||
            distractors.any(
              (VocabularyItem chosen) =>
                  _optionKey(chosen, mode) == _optionKey(candidate, mode),
            )) {
          continue;
        }
        distractors.add(candidate);
        if (distractors.length == optionCount - 1) {
          break;
        }
      }
      if (distractors.length < optionCount - 1) {
        final List<VocabularyItem> fallback =
            uniquePool
                .where(
                  (VocabularyItem item) =>
                      _optionKey(item, mode) != _optionKey(target, mode) &&
                      !distractors.any(
                        (VocabularyItem chosen) =>
                            _optionKey(chosen, mode) == _optionKey(item, mode),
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
      questions.add(
        VocabularyQuizQuestion(mode: mode, target: target, options: options),
      );
    }

    return VocabularyQuizSession._(
      List<VocabularyQuizQuestion>.unmodifiable(questions),
      List<VocabularyItem>.unmodifiable(uniquePool),
      mode,
      seed,
    );
  }

  int get index => _index;
  int get total => questions.length;
  int get correctCount => _correctCount;
  int get answeredCount => _index + (_answered ? 1 : 0);
  bool get isFinished => _index >= questions.length;
  bool get hasAnsweredCurrent => _answered;
  List<VocabularyItem> get missed => List<VocabularyItem>.unmodifiable(_missed);

  /// Riwayat jawaban sesi berjalan, dipakai rekap per kategori di layar hasil.
  List<VocabularyQuizAnswer> get answers =>
      List<VocabularyQuizAnswer>.unmodifiable(_answers);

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
    final bool isCorrect = current.isCorrectSelection(selected);
    _answered = true;
    if (isCorrect) {
      _correctCount++;
    } else {
      _missed.add(current.target);
    }
    final VocabularyQuizAnswer result = VocabularyQuizAnswer(
      question: current,
      selected: selected,
      isCorrect: isCorrect,
    );
    _answers.add(result);
    return result;
  }

  void next() {
    if (isFinished || !_answered) {
      return;
    }
    _index++;
    _answered = false;
  }

  /// Apakah sesi ini punya kata salah yang dapat diulang.
  bool get canRestartMissed => _missed.isNotEmpty;

  /// Versi aman untuk UI: `null` bila tidak ada kata salah atau soal ulang
  /// tidak dapat dibentuk (mis. akar kata unik kurang dari empat). Tidak
  /// pernah melempar sehingga transisi layar hasil tidak berakhir setengah
  /// jalan saat kandidat/filter terbatas.
  VocabularyQuizSession? tryRestartMissed() {
    if (!canRestartMissed) {
      return null;
    }
    try {
      return restartMissed();
    } on ArgumentError {
      return null;
    }
  }

  /// Sesi baru hanya berisi kata yang salah pada sesi ini. Mode diteruskan
  /// agar aturan soal tetap sama. Bila sesi awal tidak punya seed, retry tetap
  /// deterministik dari himpunan id kata salah + mode.
  VocabularyQuizSession restartMissed() {
    if (!canRestartMissed) {
      throw ArgumentError(
        'Tidak ada jawaban salah pada sesi ini untuk diulang.',
      );
    }
    final int nextSeed = seed == null
        ? stableRetrySeed(_missed, mode)
        : seed! + 1;
    final List<VocabularyItem> retryTargets = _uniqueById(_missed)
      ..sort((VocabularyItem a, VocabularyItem b) => a.id.compareTo(b.id));
    return VocabularyQuizSession.build(
      targets: retryTargets,
      pool: pool,
      mode: mode,
      maxQuestions: max(1, retryTargets.length),
      seed: nextSeed,
    );
  }

  /// Seed stabil untuk retry, tidak bergantung urutan soal atau waktu.
  static int stableRetrySeed(
    Iterable<VocabularyItem> missed,
    VocabularyQuizMode mode,
  ) {
    final List<String> ids =
        missed.map((VocabularyItem item) => item.id).toSet().toList()..sort();
    int hash = 37;
    for (final String id in ids) {
      for (final int unit in id.codeUnits) {
        hash = (hash * 31 + unit) & 0x7fffffff;
      }
    }
    for (final int unit in mode.name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static List<VocabularyItem> _uniqueById(List<VocabularyItem> items) {
    final Set<String> seen = <String>{};
    return <VocabularyItem>[
      for (final VocabularyItem item in items)
        if (seen.add(item.id)) item,
    ];
  }

  static String _optionKey(VocabularyItem item, VocabularyQuizMode mode) {
    return mode == VocabularyQuizMode.root
        ? VocabularyQuizQuestion._rootKey(item.root)
        : item.id;
  }

  static bool _sameOption(
    VocabularyItem a,
    VocabularyItem b,
    VocabularyQuizMode mode,
  ) {
    if (a.id == b.id) {
      return true;
    }
    if (mode == VocabularyQuizMode.root && a.hasRoot && b.hasRoot) {
      return _optionKey(a, mode) == _optionKey(b, mode);
    }
    return false;
  }

  static Set<String> _uniqueOptionKeys(
    List<VocabularyItem> items,
    VocabularyQuizMode mode,
  ) {
    return <String>{
      for (final VocabularyItem item in items)
        if (mode != VocabularyQuizMode.root || item.hasRoot)
          _optionKey(item, mode),
    };
  }
}
