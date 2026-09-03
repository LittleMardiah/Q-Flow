class ClozeDeletion {
  final int index;
  final String expectedAnswer;
  final int startPosition;
  final int endPosition;

  const ClozeDeletion({
    required this.index,
    required this.expectedAnswer,
    required this.startPosition,
    required this.endPosition,
  });

  @override
  String toString() =>
      'ClozeDeletion(index: $index, expectedAnswer: $expectedAnswer, '
      'start: $startPosition, end: $endPosition)';
}

class ClozeDeletionParser {
  static const String clozePattern = r'\[([^\]]+)\]';
  static final RegExp _clozeRegex = RegExp(clozePattern);

  static List<ClozeDeletion> parse(String text) {
    final deletions = <ClozeDeletion>[];
    final matches = _clozeRegex.allMatches(text);
    var index = 0;
    for (final match in matches) {
      deletions.add(
        ClozeDeletion(
          index: index,
          expectedAnswer: match.group(1)!.trim(),
          startPosition: match.start,
          endPosition: match.end,
        ),
      );
      index++;
    }
    return deletions;
  }

  static String generatePrompt(String text) {
    final deletions = parse(text);
    var prompt = '';
    var cursor = 0;
    for (final deletion in deletions) {
      prompt += text.substring(cursor, deletion.startPosition);
      final underscoreCount = deletion.expectedAnswer.length < 5
          ? 5
          : deletion.expectedAnswer.length;
      prompt += '_' * underscoreCount;
      cursor = deletion.endPosition;
    }
    prompt += text.substring(cursor);
    return prompt;
  }

  static bool hasCloze(String text) => _clozeRegex.hasMatch(text);

  static List<String> extractAnswers(String text) {
    return _clozeRegex
        .allMatches(text)
        .map((match) => match.group(1)!.trim())
        .toList();
  }
}
