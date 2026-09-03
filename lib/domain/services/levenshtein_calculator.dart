class LevenshteinCalculator {
  static int distance(String s1, String s2) {
    if (s1 == s2) return 0;

    final len1 = s1.length;
    final len2 = s2.length;

    if (len1 == 0) return len2;
    if (len2 == 0) return len1;

    var prev = List<int>.generate(len2 + 1, (i) => i);
    var curr = List<int>.filled(len2 + 1, 0);

    for (var i = 1; i <= len1; i++) {
      curr[0] = i;
      for (var j = 1; j <= len2; j++) {
        final cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
        curr[j] = _min(
          prev[j] + 1,
          curr[j - 1] + 1,
          prev[j - 1] + cost,
        );
      }
      final temp = prev;
      prev = curr;
      curr = temp;
    }

    return prev[len2];
  }

  static double ratio(String s1, String s2) {
    final total = s1.length + s2.length;
    if (total == 0) return 1.0;
    final d = distance(s1, s2);
    return (total - d) / total;
  }

  static double clampRatio(double r) => r.clamp(0.0, 1.0);

  static int _min(int a, int b, int c) {
    if (a < b) return a < c ? a : c;
    return b < c ? b : c;
  }
}
