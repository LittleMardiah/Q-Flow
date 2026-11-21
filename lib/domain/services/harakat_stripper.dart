class HarakatStripper {
  static const String harakatPattern = r'[\u064B-\u065F\u0670]';
  static final RegExp harakatRegex = RegExp(harakatPattern);

  static String strip(String text) => text.replaceAll(harakatRegex, '');

  static List<Match> findHarakat(String text) =>
      harakatRegex.allMatches(text).toList();

  static bool hasHarakat(String text) => harakatRegex.hasMatch(text);
}
