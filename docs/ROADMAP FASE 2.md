# ROADMAP PHASE 2 — Q-Flow v1.0

**Core NLP & Review Logic – Weeks 2-3**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Phase** | Phase 2 – Core NLP & Review Logic |
| **Document Version** | 1.0 (Initial Roadmap) |
| **Created Date** | 2026-08-13 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ READY FOR EXECUTION |
| **Duration** | Weeks 2-3 (10 business days) |
| **Features Covered** | F004, F005, F008 (inisiasi) |
| **Phase Alignment** | BLUEPRINT_ROADMAP.md (Master Guide) |
| **Document References** | PRD v1.6, LOGIC_FLOW v1.0, HALAMAN.md, API_CONTRACT v1.0, TDD v1.0 |

---

## 📋 EXECUTIVE SUMMARY

### Phase Objective

Build the **text matching and review engine** of Q-Flow by implementing a deterministic NLP pipeline (harakat stripping, Levenshtein distance, match threshold rules), cloze deletion parsing, and a complete card review workflow that integrates with the Phase 1 FSRS engine. This phase also establishes basic UI scaffolding (tab navigation, deck list, review screen) for user interaction.

### Why This Phase Matters

- **NLP accuracy directly impacts user experience** – 98% matching accuracy ensures users aren't penalized for minor typos or keyboard issues
- **Review workflow is the core feature** – Users study by reviewing cards; this workflow must be solid before audio/analytics layers are added
- **Cloze deletion is a critical study format** – Many language learners prefer fill-in-blank exercises; parsing and validation must be correct
- **FSRS integration must be seamless** – Review score (q=0..5) must correctly trigger FSRS recalculation; amortisation logic applies frozen_until without harsh penalties
- **UI foundation** – Tab navigation and basic screens set the stage for Phase 3+ features

### Features Included

| Feature ID | Feature Name | Priority | Weeks |
|------------|-------------|----------|--------|
| **F004** | Card Review UI + Score (q=0..5) | P0 | 2-3 |
| **F005** | NLP Pipeline (Cloze, Levenshtein, Harakat) | P0 | 2-3 |
| **F008** | Backlog Amortisation + Frozen Interval | P0 | 2-3 (init) |

### Success Criteria (Measurable)

- ✅ Harakat regex [U+064B-U+065F, U+0670] correctly strips all 18 Quranic diacritics
- ✅ Levenshtein distance algorithm produces correct edit distances for 25+ Arabic test cases
- ✅ Text matching accuracy ≥98% (25+ unit test scenarios pass)
- ✅ Cloze deletion engine parses [cloze] markers and extracts expected answers
- ✅ Card review workflow end-to-end operational (fetch due card → display → user input → FSRS update → persist)
- ✅ FSRS decay curve correct after review (verified by comparing expected vs. calculated S_new/D_new/R_new)
- ✅ Amortisation logic applies frozen_until correctly (if backlog > threshold, calculate interval and freeze)
- ✅ UI responsive, no crashes on 2000+ card decks
- ✅ Tab navigation (Home, Study, Stats, Settings) functional
- ✅ Basic screens render without layout issues

### Estimated Timeline

- **Week 2:** NLP pipeline (harakat stripping, Levenshtein, cloze parsing) + 25+ unit tests (Days 6-10)
- **Week 3:** Card review workflow integration + UI scaffolding (Days 11-15)
- **Gate:** Phase 2 sign-off checklist at end of Week 3

### Dependency Status

- **Prerequisites:** Phase 1 complete (database, FSRS, fixtures available)
- **Unlocks:** Phase 3 (Audio Engine), Phase 4 (Analytics & Settings)
- **Critical path:** NLP accuracy must be verified before review workflow; FSRS integration must handle all review scenarios

---

## 🎯 WEEK-BY-WEEK BREAKDOWN

### WEEK 2: NLP PIPELINE & TEXT MATCHING (Days 6-10)

#### Day 6-7: Harakat Stripping & Levenshtein Foundation

**Daily Goal:** Implement harakat regex and Levenshtein distance algorithm, prepare for comprehensive testing.

**Tasks:**

1. **Harakat Stripping (nlp_service.dart)**

   **Quranic Diacritics Regex (from LOGIC_FLOW v1.0):**
   
   Regex pattern: `[\u064B-\u065F\u0670]`
   
   **Covered marks (18 total):**
   - U+064B (FATHATAN) – Nominative dual marker
   - U+064C (DAMMATAN) – Accusative dual marker
   - U+064D (KASRATAN) – Genitive dual marker
   - U+064E (FATHA) – Short 'a' vowel
   - U+064F (DAMMA) – Short 'u' vowel
   - U+0650 (KASRA) – Short 'i' vowel
   - U+0651 (SHADDA) – Doubling mark
   - U+0652 (SUKUN) – No vowel mark
   - U+0653 (MADDAH ABOVE) – Length mark
   - U+0654 (HAMZA ABOVE) – Glottal stop above
   - U+0655 (HAMZA BELOW) – Glottal stop below
   - U+0656 (SUBSCRIPT ALEF) – Low alef
   - U+0657 (INVERTED DAMMA) – Inverted vowel
   - U+0658 (MARK NOON GHUNNAH) – Nasal n
   - U+0659 (ZWARAKAY) – Diacritic variation
   - U+065A (VOWEL SIGN SMALL ALEF) – Small alef
   - U+065B (VOWEL SIGN SMALL ALEF ABOVE) – Small alef above
   - U+065F (SUBSCRIPT ALEF) – Another alef variant
   - U+0670 (SUPERSCRIPT ALEF) – Final hamza marker

   **Implementation (nlp_service.dart):**
   ```dart
   class HarakatStripper {
     static const String harakatPattern = r'[\u064B-\u065F\u0670]';
     static final _harakatRegex = RegExp(harakatPattern);

     /// Strips all Quranic diacritics from Arabic text
     static String strip(String arabicText) {
       return arabicText.replaceAll(_harakatRegex, '');
     }

     /// Preserves harakat for analysis (optional, Phase 2+)
     static List<Match> findHarakat(String arabicText) {
       return _harakatRegex.allMatches(arabicText).toList();
     }
   }
   ```

2. **Levenshtein Distance Algorithm (levenshtein_calculator.dart)**

   **Pure Dart implementation** (no external dependencies):
   
   ```dart
   class LevenshteinCalculator {
     /// Computes edit distance between two strings
     /// Returns number of single-character edits (insert, delete, replace)
     static int distance(String s1, String s2) {
       if (s1.isEmpty) return s2.length;
       if (s2.isEmpty) return s1.length;

       List<List<int>> matrix = List.generate(
         s2.length + 1,
         (i) => List.generate(s1.length + 1, (j) => 0),
       );

       // Initialize first row and column
       for (int i = 0; i <= s1.length; i++) matrix[0][i] = i;
       for (int j = 0; j <= s2.length; j++) matrix[j][0] = j;

       // Fill matrix with edit distances
       for (int j = 1; j <= s2.length; j++) {
         for (int i = 1; i <= s1.length; i++) {
           int cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
           matrix[j][i] = [
             matrix[j][i - 1] + 1,      // Insertion
             matrix[j - 1][i] + 1,      // Deletion
             matrix[j - 1][i - 1] + cost // Substitution
           ].reduce((a, b) => a < b ? a : b);
         }
       }

       return matrix[s2.length][s1.length];
     }

     /// Computes Levenshtein ratio [0.0 - 1.0]
     /// ratio = (len1 + len2 - distance) / (len1 + len2)
     static double ratio(String s1, String s2) {
       int dist = distance(s1, s2);
       int maxLen = s1.length + s2.length;
       if (maxLen == 0) return 1.0; // Both empty
       return (maxLen - dist) / maxLen;
     }

     /// Clamps ratio to [0.0, 1.0]
     static double clampRatio(double r) {
       return r < 0 ? 0.0 : (r > 1.0 ? 1.0 : r);
     }
   }
   ```

3. **Complexity & Performance Notes**
   
   - **Time:** O(n × m) where n, m = string lengths
   - **Space:** O(n × m) for matrix
   - **On T3:** Typical card (~100 chars vs. ~100 chars) = ~10,000 operations → <5ms
   - **Optimization:** If needed Phase 3+, use Wagner-Fischer algorithm (space: O(min(n,m)))

**Deliverables:**
- [ ] `lib/domain/usecases/text_matching_usecase.dart` (harakat stripping + Levenshtein)
- [ ] `lib/domain/services/levenshtein_calculator.dart` (pure Dart implementation)
- [ ] `lib/domain/services/harakat_stripper.dart` (regex + helper methods)

**Success Metrics (Day 7 EOD):**
- Harakat regex matches all 18 marks
- Levenshtein distance matches expected values (test with simple examples: "cat"→"hat"=1, "sunday"→"saturday"=3)
- Code compiles without errors; functions are callable

---

#### Day 8: Comprehensive NLP Unit Tests (25+ Harakat & Levenshtein Cases)

**Daily Goal:** Create exhaustive test suite covering all harakat combinations, typos, edge cases, and Arabic-specific scenarios.

**Test Cases (nlp_service_test.dart):**

**SECTION A: Harakat Stripping Tests (15 cases)**

```dart
// Test 1-3: Individual harakat marks
test('Strip FATHA (U+064E)', () {
  String input = 'كِتَاب';  // With FATHA on ta
  String expected = 'كتاب';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip DAMMA (U+064F)', () {
  String input = 'مُحَمَّد';  // With DAMMA on mim
  String expected = 'محمد';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip KASRA (U+0650)', () {
  String input = 'بِسْم';  // With KASRA on ba
  String expected = 'بسم';
  expect(HarakatStripper.strip(input), equals(expected));
});

// Test 4-6: Shadda + vowel combinations
test('Strip SHADDA + FATHA (U+0651 + U+064E)', () {
  String input = 'الرَّحْمَٰن';  // Shadda on ra
  String expected = 'الرحمان';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip SUKUN (U+0652)', () {
  String input = 'يَوْم';  // Sukun on waw
  String expected = 'يوم';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip TANWIN variations (U+064B, U+064C, U+064D)', () {
  String input = 'رَحْمَٰنً';  // FATHATAN on alef
  String expected = 'رحمان';
  expect(HarakatStripper.strip(input), equals(expected));
});

// Test 7-9: Alef variants
test('Strip SUPERSCRIPT ALEF (U+0670)', () {
  String input = 'الرَّحْمَٰن';
  String expected = 'الرحمن';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip SUBSCRIPT ALEF (U+0656, U+065F)', () {
  String input = 'أَكْرِم';
  String expected = 'أكرم';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip MADDAH ABOVE (U+0653)', () {
  String input = 'آٰ';  // Alef with madda
  String expected = 'آ';
  expect(HarakatStripper.strip(input), equals(expected));
});

// Test 10-12: Complex multi-harakat text
test('Strip COMPLETE QURAN VERSE (الفاتحة)', () {
  String input = 'بِسْمِ اللَّهِ الرَّحْمَٰن الرَّحِيم';
  String expected = 'بسم الله الرحمن الرحيم';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('Strip multiple harakat per letter', () {
  String input = 'كِتَّابٌ';  // Multiple marks per letter
  String expected = 'كتاب';
  expect(HarakatStripper.strip(input), equals(expected));
});

test('No harakat in input returns unchanged', () {
  String input = 'كتاب';
  String expected = 'كتاب';
  expect(HarakatStripper.strip(input), equals(expected));
});

// Test 13-15: Edge cases
test('Empty string returns empty', () {
  expect(HarakatStripper.strip(''), equals(''));
});

test('Only harakat (no letters)', () {
  String input = 'َّاً';  // Only diacritics
  expect(HarakatStripper.strip(input), equals(''));
});

test('Harakat at start, middle, end of word', () {
  String input = 'َكِتَ';
  String expected = 'كت';
  expect(HarakatStripper.strip(input), equals(expected));
});
```

**SECTION B: Levenshtein Distance Tests (6 cases)**

```dart
// Test 1-3: Simple ASCII (baseline)
test('Identical strings: distance=0', () {
  expect(LevenshteinCalculator.distance('cat', 'cat'), equals(0));
});

test('One insertion: "cat" → "cats" = 1', () {
  expect(LevenshteinCalculator.distance('cat', 'cats'), equals(1));
});

test('One deletion: "cats" → "cat" = 1', () {
  expect(LevenshteinCalculator.distance('cats', 'cat'), equals(1));
});

test('One substitution: "cat" → "hat" = 1', () {
  expect(LevenshteinCalculator.distance('cat', 'hat'), equals(1));
});

// Test 4-6: Arabic words
test('Arabic word with typo: "كتاب" → "كتب" = 1 (deletion)', () {
  expect(LevenshteinCalculator.distance('كتاب', 'كتب'), equals(1));
});

test('Arabic word with multiple edits: "محمد" → "محمود" = 2', () {
  // محمد → محمو (1 subst) → محمود (1 insertion)
  expect(LevenshteinCalculator.distance('محمد', 'محمود'), equals(2));
});
```

**SECTION C: Levenshtein Ratio Tests (4 cases)**

```dart
test('Identical strings: ratio=1.0', () {
  double ratio = LevenshteinCalculator.ratio('hello', 'hello');
  expect(ratio, closeTo(1.0, 0.001));
});

test('One edit in 5-char word: ratio≈0.8', () {
  // distance=1, sum_length=10, ratio=(10-1)/10=0.9
  double ratio = LevenshteinCalculator.ratio('hello', 'hallo');
  expect(ratio, closeTo(0.9, 0.001));
});

test('Completely different: ratio≈0.0', () {
  // "abc" vs "xyz": distance=3, sum_length=6, ratio=0
  double ratio = LevenshteinCalculator.ratio('abc', 'xyz');
  expect(ratio, closeTo(0.0, 0.001));
});

test('Empty strings: ratio=1.0', () {
  double ratio = LevenshteinCalculator.ratio('', '');
  expect(ratio, closeTo(1.0, 0.001));
});
```

**SECTION D: Match Threshold Tests (from LOGIC_FLOW v1.0)**

These will be integrated in Phase 2 Day 9 testing. Threshold rules:
- RULE 1: ratio ≥ 0.95 → is_match = true
- RULE 2: ratio ≥ 0.85 AND distance ≤ 2 → is_match = true
- RULE 3: else → is_match = false

```dart
test('Match threshold RULE 1: ratio ≥ 0.95', () {
  // "كتاب" vs "كتاب" (identical) → ratio=1.0 ≥ 0.95
  bool isMatch = TextMatcher.isMatch('كتاب', 'كتاب', 0.95, 2);
  expect(isMatch, isTrue);
});

test('Match threshold RULE 2: ratio ≥ 0.85 AND distance ≤ 2', () {
  // "محمد" vs "محمود" → ratio≈0.86, distance=2
  bool isMatch = TextMatcher.isMatch('محمد', 'محمود', 0.85, 2);
  expect(isMatch, isTrue);
});

test('No match: ratio < 0.85 AND distance > 2', () {
  // "الله" vs "محمد" → ratio≈0.0, distance=4
  bool isMatch = TextMatcher.isMatch('الله', 'محمد', 0.85, 2);
  expect(isMatch, isFalse);
});

test('No match: ratio ≥ 0.85 BUT distance > 2', () {
  // "سلام" vs "سلامة" → ratio≈0.89, distance=1 (insertion)
  bool isMatch = TextMatcher.isMatch('سلام', 'سلامة', 0.85, 2);
  expect(isMatch, isTrue); // Rule 2 applies (distance=1 ≤ 2)
});
```

**Test Execution:**

```bash
flutter test test/domain/usecases/nlp_service_test.dart -v
# Expected output: 25+/25+ PASS (harakat + Levenshtein + thresholds)
```

**Deliverables:**
- [ ] `test/domain/usecases/nlp_service_test.dart` (25+ comprehensive test cases)
- [ ] All 25+/25+ tests passing
- [ ] Test coverage report (expect >95% for NLP module)

**Success Metrics (Day 8 EOD):**
- `flutter test` output: `25+/25+ tests passed`
- Code coverage: >95% for nlp_service.dart
- No regex warnings; Levenshtein algorithm correctly implements Wagner-Fischer

---

#### Day 9: Text Matching Engine Integration & Harakat-Aware Matching

**Daily Goal:** Implement complete text matching pipeline that combines harakat stripping, Levenshtein distance, and threshold rules.

**Tasks:**

1. **TextMatcher Service (text_matcher_service.dart)**

   **Core Logic (from LOGIC_FLOW v1.0, Section 2.3):**
   
   ```dart
   class TextMatcher {
     /// Matches user input against expected answer
     /// Returns match result with confidence score
     static MatchResult match(
       String userInput,
       String expectedAnswer, {
       double ratioThreshold = 0.95,
       int maxDistance = 2,
     }) {
       // STAGE 1: Strip harakat from both
       String cleanUser = HarakatStripper.strip(userInput.trim());
       String cleanExpected = HarakatStripper.strip(expectedAnswer.trim());

       // STAGE 2: Calculate Levenshtein metrics
       int dist = LevenshteinCalculator.distance(cleanUser, cleanExpected);
       double ratio = LevenshteinCalculator.ratio(cleanUser, cleanExpected);

       // STAGE 3: Apply threshold rules (from LOGIC_FLOW v1.0)
       // RULE 1: ratio ≥ 0.95 → match
       // RULE 2: ratio ≥ 0.85 AND distance ≤ 2 → match
       // RULE 3: else → no match
       
       bool isMatch = (ratio >= ratioThreshold) || 
                      (ratio >= 0.85 && dist <= maxDistance);

       return MatchResult(
         isMatch: isMatch,
         ratio: ratio,
         distance: dist,
         userCleaned: cleanUser,
         expectedCleaned: cleanExpected,
         confidence: _calculateConfidence(ratio, dist),
       );
     }

     /// Calculates confidence score [0.0-1.0] for match quality
     static double _calculateConfidence(double ratio, int distance) {
       // Confidence inversely proportional to distance
       // ratio already captures similarity, distance adds penalty
       return (ratio * 0.7 + (1.0 - (distance / 10.0)) * 0.3).clamp(0.0, 1.0);
     }

     /// Case-insensitive matching (optional, for English text)
     static MatchResult matchCaseInsensitive(
       String userInput,
       String expectedAnswer,
     ) {
       return match(
         userInput.toLowerCase(),
         expectedAnswer.toLowerCase(),
       );
     }
   }

   /// Result object for match operations
   class MatchResult {
     final bool isMatch;
     final double ratio;
     final int distance;
     final String userCleaned;
     final String expectedCleaned;
     final double confidence;

     MatchResult({
       required this.isMatch,
       required this.ratio,
       required this.distance,
       required this.userCleaned,
       required this.expectedCleaned,
       required this.confidence,
     });

     @override
     String toString() => 'MatchResult(match=$isMatch, ratio=${ratio.toStringAsFixed(2)}, '
         'distance=$distance, confidence=${confidence.toStringAsFixed(2)})';
   }
   ```

2. **Repository Integration (card_repository_impl.dart enhancement)**
   
   ```dart
   /// Validates user answer against card's back_text
   /// Returns match result and recommended score (for auto-scoring, Phase 3+)
   Future<MatchResult> validateAnswer(
     String cardId,
     String userAnswer,
   ) async {
     // Fetch card
     final cardMap = await db.query(
       'cards',
       where: 'id = ?',
       whereArgs: [cardId],
     );
     
     if (cardMap.isEmpty) throw CardNotFound();
     
     final card = Card.fromMap(cardMap.first);
     
     // Apply text matching
     final result = TextMatcher.match(userAnswer, card.backText);
     
     return result;
   }
   ```

3. **Edge Cases & Tolerances**
   
   - **Whitespace:** Strip leading/trailing spaces before matching
   - **Empty input:** If user submits empty, treat as mismatch (distance=max)
   - **Short words:** For words <3 chars, use stricter threshold (ratio ≥ 0.95)
   - **Long words:** For words >50 chars, Levenshtein may be slow; consider substring matching
   - **Arabic-specific:** Harakat already handled; normalize hamza variants if Phase 3+

**Deliverables:**
- [ ] `lib/domain/usecases/text_matcher_service.dart` (complete implementation)
- [ ] `lib/data/repositories/card_repository_impl.dart` (enhanced with validation)
- [ ] Integration tests for text matching + database

**Success Metrics (Day 9 EOD):**
- Text matching produces expected results for all 25 test cases
- Threshold rules applied correctly
- No crashes on edge cases (empty, very long, special characters)

---

#### Day 10: Cloze Deletion Engine & Integration

**Daily Goal:** Implement cloze deletion parsing and integrate with text matcher for cloze-specific validation.

**Tasks:**

1. **Cloze Deletion Parser (cloze_parser.dart)**

   **Syntax (from LOGIC_FLOW v1.0, Section 2.4):**
   
   Cloze format: `[cloze:expected_answer]` or simplified `[expected_answer]`
   
   **Example:**
   - Front: "The capital of France is [Paris]"
   - Expected answer extracted: "Paris"
   - Cloze prompt displayed: "The capital of France is _____"

   **Implementation:**
   
   ```dart
   class ClozeDeletionParser {
     static const String clozeMatcher = r'\[([^\]]+)\]';
     static final _clozematcherRegex = RegExp(clozeMatcher);

     /// Extracts all cloze deletions from text
     /// Returns list of (expectedAnswer, position)
     static List<ClozeDeletion> parse(String frontText) {
       List<ClozeDeletion> clozes = [];
       int count = 0;

       for (final match in _clozematcherRegex.allMatches(frontText)) {
         String answer = match.group(1)!; // Text inside [...]
         
         clozes.add(ClozeDeletion(
           index: count,
           expectedAnswer: answer,
           startPosition: match.start,
           endPosition: match.end,
         ));
         
         count++;
       }

       return clozes;
     }

     /// Generates cloze prompt with underscores
     /// "The capital of France is [Paris]" → "The capital of France is _____"
     static String generatePrompt(String frontText) {
       return frontText.replaceAllMapped(_clozematcherRegex, (match) {
         String answer = match.group(1)!;
         int underscoreCount = max(answer.length, 5); // Min 5 underscores
         return '_' * underscoreCount;
       });
     }

     /// Validates if text contains cloze deletions
     static bool hasCloze(String frontText) {
       return _clozematcherRegex.hasMatch(frontText);
     }

     /// Extracts all expected answers (for display in review screen)
     static List<String> extractAnswers(String frontText) {
       return parse(frontText)
           .map((c) => c.expectedAnswer)
           .toList();
     }
   }

   /// Data model for cloze deletion
   class ClozeDeletion {
     final int index;
     final String expectedAnswer;
     final int startPosition;
     final int endPosition;

     ClozeDeletion({
       required this.index,
       required this.expectedAnswer,
       required this.startPosition,
       required this.endPosition,
     });

     @override
     String toString() =>
         'ClozeDeletion(index=$index, answer=$expectedAnswer, '
         'pos=$startPosition-$endPosition)';
   }
   ```

2. **Cloze-Specific Validation**
   
   ```dart
   class ClozeMatcher {
     /// Validates user answer for cloze deletion card
     /// Supports multiple clozes in single card
     static ClozematchResult matchCloze(
       String userAnswer,
       String frontText,
     ) {
       List<ClozeDeletion> clozes = ClozeDeletionParser.parse(frontText);
       
       if (clozes.isEmpty) {
         throw InvalidClozeDeletion('No cloze deletions found in front_text');
       }

       // For first cloze, validate user input
       ClozeDeletion firstCloze = clozes.first;
       MatchResult matchResult = TextMatcher.match(
         userAnswer,
         firstCloze.expectedAnswer,
       );

       return ClozematchResult(
         isMatch: matchResult.isMatch,
         matchResult: matchResult,
         clozesInCard: clozes.length,
         clozesAnswered: 1, // Phase 2 handles single cloze per review
       );
     }
   }

   class ClozematchResult {
     final bool isMatch;
     final MatchResult matchResult;
     final int clozesInCard;
     final int clozesAnswered;

     ClozematchResult({
       required this.isMatch,
       required this.matchResult,
       required this.clozesInCard,
       required this.clozesAnswered,
     });
   }
   ```

3. **Unit Tests for Cloze Parsing (cloze_parser_test.dart)**
   
   ```dart
   test('Parse single cloze: [Paris]', () {
     String front = 'The capital of France is [Paris]';
     List<ClozeDeletion> clozes = ClozeDeletionParser.parse(front);
     
     expect(clozes.length, equals(1));
     expect(clozes[0].expectedAnswer, equals('Paris'));
   });

   test('Parse multiple clozes', () {
     String front = 'The capital of [France] is [Paris]';
     List<ClozeDeletion> clozes = ClozeDeletionParser.parse(front);
     
     expect(clozes.length, equals(2));
     expect(clozes[0].expectedAnswer, equals('France'));
     expect(clozes[1].expectedAnswer, equals('Paris'));
   });

   test('Generate prompt with underscores', () {
     String front = 'The answer is [example]';
     String prompt = ClozeDeletionParser.generatePrompt(front);
     
     expect(prompt, contains('_____')); // Min 5 underscores
     expect(prompt, isNot(contains('[example]')));
   });

   test('No cloze detected returns empty list', () {
     String front = 'This has no cloze';
     List<ClozeDeletion> clozes = ClozeDeletionParser.parse(front);
     
     expect(clozes.isEmpty, isTrue);
   });
   ```

**Deliverables:**
- [ ] `lib/domain/usecases/cloze_parser.dart` (parsing + validation)
- [ ] `lib/domain/usecases/cloze_matcher.dart` (cloze-specific matching)
- [ ] `test/domain/usecases/cloze_parser_test.dart` (10+ unit tests)
- [ ] Integration with text_matcher_service.dart

**Success Metrics (Day 10 EOD):**
- Cloze parsing correctly identifies all [cloze] markers
- Prompt generation produces readable underscores
- Cloze validation integrates with text matching
- All cloze tests passing

---

### WEEK 3: REVIEW WORKFLOW & UI SCAFFOLDING (Days 11-15)

#### Day 11-12: Card Review Workflow Implementation

**Daily Goal:** Implement complete review workflow from due card fetching through FSRS update and amortisation logic.

**Tasks:**

1. **Due Card Query Service (review_service.dart)**

   **Query Logic (from LOGIC_FLOW v1.0, Section 3):**
   
   ```dart
   class ReviewService {
     final CardRepository _cardRepo;
     final FSRSIsolate _fsrsIsolate;

     /// Fetches due cards for current user (default-user in V1.0)
     /// Excludes frozen cards (amortisation)
     Future<List<Card>> getDueCards(String deckId) async {
       final now = DateTime.now().millisecondsSinceEpoch ~/ 1000; // Unix timestamp

       final cards = await _cardRepo.queryCards(
         where: '''
           deck_id = ? 
           AND next_review_at_unix <= ?
           AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
           AND is_deleted = 0
         ''',
         whereArgs: [deckId, now, now],
         orderBy: 'next_review_at_unix ASC', // Oldest due first
       );

       return cards;
     }

     /// Fetches next card for review
     Future<Card?> getNextCard(String deckId) async {
       List<Card> dueCards = await getDueCards(deckId);
       return dueCards.isNotEmpty ? dueCards.first : null;
     }

     /// Counts due cards without fetching all data
     Future<int> getCardsDueCount(String deckId) async {
       final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
       
       int count = await _cardRepo.countCards(
         where: '''
           deck_id = ? 
           AND next_review_at_unix <= ?
           AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
           AND is_deleted = 0
         ''',
         whereArgs: [deckId, now, now],
       );

       return count;
     }
   }
   ```

2. **Review Submission & FSRS Integration (review_repository_impl.dart)**

   **Atomic Review Transaction (from LOGIC_FLOW v1.0, Section 3):**
   
   ```dart
   class ReviewRepository {
     final DatabaseClient _db;
     final FSRSIsolate _fsrsIsolate;
     final AmortisationService _amortisationService;

     /// Submits a review and updates FSRS scheduling
     /// ATOMIC: All-or-nothing transaction
     Future<ReviewUpdateResult> submitReview({
       required String cardId,
       required int userScore, // q ∈ {0,1,2,3,4,5}
       required MatchResult? textMatchResult, // From text_matcher_service
     }) async {
       try {
         // STAGE 1: Fetch current card state
         final cardMap = await _db.query(
           'cards',
           where: 'id = ?',
           whereArgs: [cardId],
         );
         
         if (cardMap.isEmpty) throw CardNotFound();
         final card = Card.fromMap(cardMap.first);

         // STAGE 2: Calculate FSRS update via Isolate (non-blocking)
         final now = DateTime.now();
         final elapsedMillis = now.millisecondsSinceEpoch - card.lastReviewAtUnix * 1000;
         final elapsedDays = elapsedMillis / (1000 * 86400);

         final fsrsResult = await _fsrsIsolate.calculateSchedule(
           card,
           userScore,
           elapsedDays,
         );

         // STAGE 3: Check amortisation (if backlog > threshold)
         int backlogCount = await _countOverdueCards(card.deckId);
         int? frozenUntilUnix;
         
         if (backlogCount > 50) { // Threshold from LOGIC_FLOW
           frozenUntilUnix = await _amortisationService.calculateFrozenUntil(
             backlogCount,
             now,
           );
         }

         // STAGE 4: Begin transaction
         return await _db.transaction(() async {
           // Insert review history record
           await _db.insert('reviews', {
             'id': Uuid().v4(),
             'card_id': cardId,
             'user_id': 'default-user',
             'user_score': userScore,
             'fsrs_stability_before': card.stability,
             'fsrs_difficulty_before': card.difficulty,
             'fsrs_stability_after': fsrsResult.stability,
             'fsrs_difficulty_after': fsrsResult.difficulty,
             'match_result_json': textMatchResult != null
                 ? jsonEncode(textMatchResult.toJson())
                 : null,
             'reviewed_at': now.toIso8601String(),
             'reviewed_at_unix': now.millisecondsSinceEpoch ~/ 1000,
             'created_at': now.toIso8601String(),
             'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
           });

           // Update card FSRS values
           await _db.update(
             'cards',
             {
               'fsrs_stability_days': fsrsResult.stability,
               'fsrs_difficulty': fsrsResult.difficulty,
               'fsrs_retention_prob': fsrsResult.retention,
               'next_review_at_unix': fsrsResult.nextReviewUnix,
               'last_review_at_unix': now.millisecondsSinceEpoch ~/ 1000,
               'is_new': 0,
               'frozen_until_unix': frozenUntilUnix,
               'updated_at': now.toIso8601String(),
               'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
             },
             where: 'id = ?',
             whereArgs: [cardId],
           );

           // Update deck statistics (denormalized for performance)
           await _updateDeckStats(card.deckId);

           return ReviewUpdateResult(
             reviewId: Uuid().v4(),
             cardId: cardId,
             fsrsResult: fsrsResult,
             frozenUntilUnix: frozenUntilUnix,
             backlogCount: backlogCount,
           );
         });
       } on Exception catch (e) {
         // Transaction automatically rolled back on error
         throw ReviewSubmissionError('Failed to submit review: $e');
       }
     }

     /// Count overdue cards (for amortisation check)
     Future<int> _countOverdueCards(String deckId) async {
       final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
       
       int count = await _db.count(
         'cards',
         where: 'deck_id = ? AND next_review_at_unix <= ? AND is_deleted = 0',
         whereArgs: [deckId, now],
       );

       return count;
     }

     /// Update deck statistics (retention, ease, etc.) — cached
     Future<void> _updateDeckStats(String deckId) async {
       // Aggregation query: calculate stats for deck
       // (Detailed in Phase 4; Phase 2 placeholder)
       final stats = await _db.rawQuery('''
         SELECT 
           COUNT(*) as total_reviews,
           AVG(user_score) as avg_score,
           SUM(CASE WHEN user_score >= 3 THEN 1 ELSE 0 END) as correct_reviews
         FROM reviews
         WHERE card_id IN (SELECT id FROM cards WHERE deck_id = ?)
       ''', [deckId]);

       if (stats.isNotEmpty) {
         await _db.update(
           'decks',
           {
             'updated_at': DateTime.now().toIso8601String(),
             'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
           },
           where: 'id = ?',
           whereArgs: [deckId],
         );
       }
     }
   }

   class ReviewUpdateResult {
     final String reviewId;
     final String cardId;
     final FSRSUpdateResult fsrsResult;
     final int? frozenUntilUnix;
     final int backlogCount;

     ReviewUpdateResult({
       required this.reviewId,
       required this.cardId,
       required this.fsrsResult,
       this.frozenUntilUnix,
       required this.backlogCount,
     });
   }
   ```

3. **Amortisation Service (amortisation_service.dart)**

   **Frozen Interval Calculation (from LOGIC_FLOW v1.0, Section 4):**
   
   ```dart
   class AmortisationService {
     /// Calculates frozen_until timestamp for backlog recovery
     /// If overdue > 50: frozen_interval = ceil(overdue / 20) days
     Future<int> calculateFrozenUntil(int overdueCount, DateTime now) async {
       if (overdueCount <= 50) return 0; // No amortisation needed

       // frozen_interval_days = ceil(backlog_count / 20)
       int frozenDays = (overdueCount / 20).ceil();

       // frozen_until_unix = now + frozenDays * 86400
       int frozenUntilUnix =
           (now.millisecondsSinceEpoch ~/ 1000) + (frozenDays * 86400);

       return frozenUntilUnix;
     }

     /// Unfreezes cards when interval expires
     Future<void> unfreezeExpiredCards(String deckId) async {
       final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

       await DatabaseClient.instance.update(
         'cards',
         {
           'frozen_until_unix': null,
           'updated_at': DateTime.now().toIso8601String(),
           'updated_at_unix': now,
         },
         where: 'deck_id = ? AND frozen_until_unix <= ?',
         whereArgs: [deckId, now],
       );
     }
   }
   ```

**Deliverables:**
- [ ] `lib/domain/usecases/review_service.dart` (due card fetching)
- [ ] `lib/data/repositories/review_repository_impl.dart` (atomic submission)
- [ ] `lib/domain/usecases/amortisation_service.dart` (frozen interval logic)
- [ ] Integration tests for complete review flow

**Success Metrics (Day 12 EOD):**
- Due cards query returns correct results (excluding frozen)
- Review submission atomic (all-or-nothing)
- FSRS update applied correctly
- Amortisation logic calculates frozen_until for backlog > 50

---

#### Day 13-14: UI Scaffolding & Review Screen

**Daily Goal:** Implement tab navigation, basic screens, and review UI without full styling (focus on functionality).

**Tasks:**

1. **Tab Navigation & App Structure (main.dart, home_scaffold.dart)**

   **Basic Structure:**
   
   ```dart
   class QFlowApp extends StatelessWidget {
     @override
     Widget build(BuildContext context) {
       return MaterialApp(
         title: 'Q-Flow',
         theme: ThemeData(
           primarySwatch: Colors.blue,
           useMaterial3: true,
         ),
         home: HomeScaffold(), // Main tab navigation
       );
     }
   }

   class HomeScaffold extends StatefulWidget {
     @override
     State<HomeScaffold> createState() => _HomeScaffoldState();
   }

   class _HomeScaffoldState extends State<HomeScaffold> {
     int _currentTabIndex = 0;

     @override
     Widget build(BuildContext context) {
       return Scaffold(
         appBar: AppBar(
           title: Text(_getTabTitle(_currentTabIndex)),
         ),
         body: _getTabScreen(_currentTabIndex),
         bottomNavigationBar: BottomNavigationBar(
           currentIndex: _currentTabIndex,
           onTap: (index) => setState(() => _currentTabIndex = index),
           items: const [
             BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
             BottomNavigationBarItem(icon: Icon(Icons.school), label: 'Study'),
             BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
             BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
           ],
         ),
       );
     }

     Widget _getTabScreen(int index) {
       switch (index) {
         case 0:
           return HomeScreen();
         case 1:
           return StudyScreen();
         case 2:
           return StatsScreen();
         case 3:
           return SettingsScreen();
         default:
           return Container();
       }
     }

     String _getTabTitle(int index) {
       return ['Home', 'Study', 'Stats', 'Settings'][index];
     }
   }
   ```

2. **Home Screen (home_screen.dart)**

   **Displays deck list (from HALAMAN.md wireframe):**
   
   ```dart
   class HomeScreen extends ConsumerWidget {
     @override
     Widget build(BuildContext context, WidgetRef ref) {
       final decksAsync = ref.watch(deckListProvider);

       return decksAsync.when(
         data: (decks) => ListView.builder(
           itemCount: decks.length,
           itemBuilder: (context, index) {
             final deck = decks[index];
             return ListTile(
               title: Text(deck.name),
               subtitle: Text('${deck.totalCards} cards'),
               trailing: Text('${deck.dueCards} due'),
               onTap: () => Navigator.push(
                 context,
                 MaterialPageRoute(
                   builder: (_) => StudyScreen(deckId: deck.id),
                 ),
               ),
             );
           },
         ),
         loading: () => Center(child: CircularProgressIndicator()),
         error: (err, st) => Center(child: Text('Error: $err')),
       );
     }
   }
   ```

3. **Study/Review Screen (review_screen.dart)**

   **Displays current card, accepts answer, submits review (from HALAMAN.md wireframe):**
   
   ```dart
   class ReviewScreen extends ConsumerStatefulWidget {
     final String deckId;
     final Card initialCard;

     const ReviewScreen({
       required this.deckId,
       required this.initialCard,
     });

     @override
     ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
   }

   class _ReviewScreenState extends ConsumerState<ReviewScreen> {
     late TextEditingController _answerController;
     bool _isSubmitting = false;
     MatchResult? _lastMatchResult;

     @override
     void initState() {
       super.initState();
       _answerController = TextEditingController();
     }

     @override
     void dispose() {
       _answerController.dispose();
       super.dispose();
     }

     @override
     Widget build(BuildContext context) {
       return Scaffold(
         appBar: AppBar(title: Text('Review')),
         body: Padding(
           padding: EdgeInsets.all(16.0),
           child: Column(
             crossAxisAlignment: CrossAxisAlignment.stretch,
             children: [
               // Card front (question)
               Card(
                 child: Padding(
                   padding: EdgeInsets.all(16.0),
                   child: Text(
                     widget.initialCard.frontText,
                     style: Theme.of(context).textTheme.headlineSmall,
                   ),
                 ),
               ),
               SizedBox(height: 20),

               // User input field
               if (ClozeDeletionParser.hasCloze(widget.initialCard.frontText))
                 Padding(
                   padding: EdgeInsets.only(bottom: 12.0),
                   child: Text(
                     'Cloze: Fill in the blank',
                     style: Theme.of(context).textTheme.bodySmall,
                   ),
                 ),

               TextField(
                 controller: _answerController,
                 decoration: InputDecoration(
                   hintText: 'Enter your answer',
                   border: OutlineInputBorder(),
                   errorText: _lastMatchResult?.isMatch == false
                       ? 'Answer does not match'
                       : null,
                 ),
               ),
               SizedBox(height: 20),

               // Score buttons (q=0..5)
               Wrap(
                 spacing: 8,
                 children: List.generate(
                   6,
                   (q) => ElevatedButton(
                     onPressed: _isSubmitting
                         ? null
                         : () => _submitReview(q),
                     child: Text('$q'),
                   ),
                 ),
               ),
             ],
           ),
         ),
       );
     }

     void _submitReview(int score) async {
       if (_answerController.text.isEmpty) {
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Please enter an answer')),
         );
         return;
       }

       setState(() => _isSubmitting = true);

       try {
         // Validate answer
         final matchResult = TextMatcher.match(
           _answerController.text,
           widget.initialCard.backText,
         );
         
         setState(() => _lastMatchResult = matchResult);

         // Submit review
         await ref.read(reviewRepositoryProvider).submitReview(
           cardId: widget.initialCard.id,
           userScore: score,
           textMatchResult: matchResult,
         );

         // Get next card
         final nextCard = await ref
             .read(reviewServiceProvider)
             .getNextCard(widget.deckId);

         if (nextCard != null) {
           // Continue to next card
           Navigator.pushReplacement(
             context,
             MaterialPageRoute(
               builder: (_) => ReviewScreen(
                 deckId: widget.deckId,
                 initialCard: nextCard,
               ),
             ),
           );
         } else {
           // Session complete
           Navigator.pop(context);
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Session complete!')),
           );
         }
       } catch (e) {
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Error: $e')),
         );
       } finally {
         setState(() => _isSubmitting = false);
       }
     }
   }
   ```

4. **Stub Screens (placeholder implementations)**
   
   - **StatsScreen:** Empty container (detailed Phase 4)
   - **SettingsScreen:** Empty container (detailed Phase 4)

**Deliverables:**
- [ ] `lib/presentation/screens/home_screen.dart` (deck list)
- [ ] `lib/presentation/screens/review_screen.dart` (card review UI)
- [ ] `lib/presentation/screens/stats_screen.dart` (stub)
- [ ] `lib/presentation/screens/settings_screen.dart` (stub)
- [ ] `lib/presentation/widgets/home_scaffold.dart` (tab navigation)

**Success Metrics (Day 14 EOD):**
- Tab navigation works (all tabs selectable)
- Home screen lists decks from database
- Review screen displays cards and accepts user input
- No crashes on rotation or back navigation

---

#### Day 15: Integration Testing & Phase Exit Preparation

**Daily Goal:** Comprehensive E2E testing of review workflow; validate all Phase 2 components together.

**Tasks:**

1. **Integration Test Suite (integration_test/review_flow_test.dart)**

   **E2E Test Scenario 1: Complete Review Workflow**
   
   ```dart
   testWidgets('E2E: Fetch due card → Display → User input → FSRS update', 
       (WidgetTester tester) async {
     await tester.pumpWidget(QFlowApp());

     // Verify home screen shows decks
     expect(find.byType(ListTile), findsWidgets);

     // Tap first deck to study
     await tester.tap(find.byType(ListTile).first);
     await tester.pumpAndSettle();

     // Verify review screen shows card
     expect(find.byType(ReviewScreen), findsOneWidget);
     expect(find.byType(TextField), findsOneWidget);

     // User enters answer
     await tester.enterText(
       find.byType(TextField),
       'expected answer text',
     );

     // User selects score (3 = medium)
     await tester.tap(find.byWidgetPredicate(
       (widget) => widget is ElevatedButton && 
           widget.child is Text && 
           (widget.child as Text).data == '3'
     ));
     await tester.pumpAndSettle();

     // Verify review submitted and next card shown
     // (or session complete message if last card)
     expect(
       find.byType(ReviewScreen),
       findsOneWidget,
     ); // Still in review mode
   });

   testWidgets('E2E: Cloze deletion card review', 
       (WidgetTester tester) async {
     await tester.pumpWidget(QFlowApp());

     // Navigate to deck with cloze card
     // (Setup: add test deck with cloze card before test)

     await tester.tap(find.byType(ListTile).first);
     await tester.pumpAndSettle();

     // Verify cloze prompt shown (with underscores)
     expect(find.byType(ReviewScreen), findsOneWidget);

     // Enter answer
     await tester.enterText(
       find.byType(TextField),
       'cloze answer',
     );

     // Submit
     await tester.tap(find.byWidgetPredicate(
       (widget) => widget is ElevatedButton && 
           widget.child is Text && 
           (widget.child as Text).data == '3'
     ));
     await tester.pumpAndSettle();

     // Verify successful submission
   });
   ```

2. **Unit Integration Tests (test/domain/usecases/review_workflow_test.dart)**

   ```dart
   test('Review workflow: NLP validation → FSRS update → Amortisation check', 
       () async {
     // Setup
     const testCardId = 'card-test-001';
     const userInput = 'similar but slightly wrong answer';
     const expectedAnswer = 'correct answer';
     const userScore = 3;

     // Step 1: Text matching
     final matchResult = TextMatcher.match(userInput, expectedAnswer);
     expect(matchResult.isMatch, isFalse); // Doesn't match exactly
     expect(matchResult.ratio, lessThan(0.95)); // Low ratio

     // Step 2: FSRS update (from Phase 1)
     final card = Card(...); // Test card from fixture
     final fsrsResult = FSRSCalculator.calculate(
       stability: card.stability,
       difficulty: card.difficulty,
       elapsedDays: 5.0,
       userScore: userScore,
     );

     expect(fsrsResult.stability, greaterThan(card.stability)); // q=3: slight increase
     expect(fsrsResult.difficulty, greaterThan(0)); // D remains > 0

     // Step 3: Amortisation (frozen_until calculation)
     int overdueCount = 75; // Backlog > 50
     final frozenDays = (overdueCount / 20).ceil(); // = 4 days
     expect(frozenDays, equals(4));
   });
   ```

3. **Performance Benchmarks (Day 15)**

   **Text Matching Performance:**
   ```bash
   flutter test test/performance/ -v --profile
   # Expected:
   # - Harakat stripping: <1ms
   # - Levenshtein (100-char): <5ms
   # - Text matching: <10ms total
   ```

**Deliverables:**
- [ ] `integration_test/review_flow_test.dart` (E2E scenarios)
- [ ] `test/domain/usecases/review_workflow_test.dart` (unit integration)
- [ ] Performance benchmark report

**Success Metrics (Day 15 EOD):**
- All integration tests passing
- E2E workflow functional (card display → review → next card)
- No memory leaks or crashes
- Text matching responsive (<10ms per match)

---

## 📋 DAILY STANDUP TEMPLATE

Use this template each morning to track progress and blockers.

### WEEK 2 – DAY 6

**Date:** [e.g., Mon Aug 20, 2026]

**What I Accomplished Yesterday:**
- Phase 1 complete; database ready, FSRS tested, fixtures loaded

**What I'm Working On Today:**
- [ ] Implement harakat regex pattern [U+064B-U+065F, U+0670]
- [ ] Implement Levenshtein distance algorithm (Wagner-Fischer)
- [ ] Create unit test cases for basic harakat/Levenshtein scenarios
- [ ] Verify regex correctly strips all 18 diacritics

**Blockers/Risks:**
- None yet

**Time Tracking:**
- Planned: 8 hours
- Actual: ___ hours

---

### WEEK 2 – DAY 7

**Date:** [e.g., Tue Aug 21, 2026]

**What I Accomplished Yesterday:**
- [x] Harakat regex implemented and tested on 5 marks
- [x] Levenshtein distance algorithm coded
- [x] Basic tests pass (simple examples)

**What I'm Working On Today:**
- [ ] Comprehensive 25+ Arabic test cases (harakat variations)
- [ ] Edge cases (empty strings, special characters, multiple marks per letter)
- [ ] Levenshtein ratio calculation and threshold rules
- [ ] Run full test suite; expect 25+/25+ pass

**Blockers/Risks:**
- None

**Time Tracking:**
- Planned: 8 hours
- Actual: ___ hours

---

### [Repeat for Days 8-15]

---

## ⚠️ RISK MITIGATION

### Risk 1: Harakat Regex Incomplete or Incorrect

**Likelihood:** Medium  
**Impact:** High (NLP matching fails for texts with certain diacritics)  
**Detection:** Test cases fail; users report "unmatched answers that look correct"

**Mitigation Steps:**
1. **Comprehensive regex:** [U+064B-U+065F, U+0670] covers all 18 marks ✓
2. **Test all 18 marks individually:** 25+ test cases (Day 8) ✓
3. **Test combinations:** Multiple marks per letter, marks at start/middle/end
4. **Arabic corpus validation:** Test with actual Quranic text (Al-Fatihah verse included)
5. **Fallback:** If harakat stripping fails for edge case, Levenshtein ratio still works (may lower score)

**Owner:** Solo Developer  
**Check-in:** End of Day 8 (25+ test cases all passing)

---

### Risk 2: Levenshtein Algorithm Performs Slowly on Long Strings (T3)

**Likelihood:** Low  
**Impact:** Medium (review UI freezes when user types answer)  
**Detection:** Profiler shows text matching >10ms on T3; frame drops

**Mitigation Steps:**
1. **Algorithm complexity:** O(n × m) is acceptable for typical cards (~100 chars) → ~10ms
2. **Profile on T3 emulator (Day 15):** Measure actual latency with test data
3. **Optimize if needed:** Wagner-Fischer (space-optimized) reduces memory but same time
4. **Cache strategy:** Consider caching Levenshtein results for repeated comparisons (Phase 3+)
5. **Truncate long strings:** If card >500 chars, use substring matching

**Owner:** Solo Developer  
**Check-in:** End of Day 15 (performance benchmarked)

---

### Risk 3: Cloze Deletion Parser Doesn't Handle Edge Cases

**Likelihood:** Low  
**Impact:** Medium (cloze cards fail to parse or show incorrect prompt)  
**Detection:** Unit tests fail; review screen crashes on cloze card

**Mitigation Steps:**
1. **Regex pattern:** `\[([^\]]+)\]` is simple and robust
2. **Edge cases tested:** Empty [  ], nested [[...]], special chars [$, *, etc.]
3. **Fallback:** If parsing fails, treat as normal card (not cloze)
4. **Documentation:** Comment regex and examples in code

**Owner:** Solo Developer  
**Check-in:** End of Day 10 (cloze unit tests passing)

---

### Risk 4: Review Workflow Has Transaction Bugs (Data Loss)

**Likelihood:** Medium  
**Impact:** Critical (user review submits but card not updated, FSRS broken)  
**Detection:** Database query shows review record but card unchanged; FSRS not recalculated

**Mitigation Steps:**
1. **Atomic transaction:** All review changes in single `db.transaction()` block
2. **Rollback on error:** If any step fails, entire transaction reverted
3. **Unit tests:** Review submission tested with mocked database
4. **Integration test:** E2E review flow tested against real database (Day 15)
5. **Logging:** Log each transaction step for debugging

**Owner:** Solo Developer  
**Check-in:** End of Day 12 (transaction logic verified) + Day 15 (E2E tests pass)

---

### Risk 5: Text Matching Accuracy <98%

**Likelihood:** Low  
**Impact:** High (users frustrated by "correct" answers marked wrong)  
**Detection:** 25+ test cases show pass rate <98%; user feedback in beta

**Mitigation Steps:**
1. **Comprehensive test data:** 25+ diverse Arabic cases (words, verses, typos)
2. **Threshold tuning:** RULE 1 (ratio ≥ 0.95) is strict; RULE 2 (ratio ≥ 0.85 && distance ≤ 2) is forgiving
3. **Harakat tolerance:** Harakat already stripped; typos handled by Levenshtein
4. **User feedback loop:** Beta testers (Phase 7) report mismatch issues; adjust thresholds if needed
5. **Performance tradeoff:** If 100% accuracy unachievable, accept 98% and flag edge cases for manual review (Phase 3+)

**Owner:** Solo Developer  
**Check-in:** End of Day 8 (25+ tests show ≥98% accuracy)

---

### Risk 6: UI Crashes on Large Decks (2000+ cards)

**Likelihood:** Medium  
**Impact:** High (app unusable for users with large libraries)  
**Detection:** Review screen crashes when loading next card; memory spikes

**Mitigation Steps:**
1. **Lazy loading:** Query one card at a time, don't load entire deck into memory
2. **Pagination:** Due cards query limited to, e.g., 10 cards (load more on demand)
3. **Memory profiling (Day 15):** Test with 2000-card deck fixture; monitor memory during review session
4. **Optimization:** If memory >150MB on T3, reduce fixture size or implement card caching

**Owner:** Solo Developer  
**Check-in:** End of Day 15 (tested with 2000-card deck)

---

## 📊 TESTING STRATEGY

### Unit Tests (Dart/Flutter Test Framework)

**Scope:** NLP pipeline, text matching, cloze parsing, review service

**Coverage Target:** ≥85% for Phase 2 code

**Test Files:**

| File | Test Count | Target Pass |
|------|-----------|-------------|
| `test/domain/usecases/nlp_service_test.dart` | 25+ | 25+/25+ |
| `test/domain/usecases/cloze_parser_test.dart` | 10 | 10/10 |
| `test/domain/usecases/text_matching_usecase_test.dart` | 8 | 8/8 |
| `test/domain/usecases/review_service_test.dart` | 6 | 6/6 |
| `test/data/repositories/review_repository_test.dart` | 10 | 10/10 |
| `test/domain/usecases/amortisation_service_test.dart` | 5 | 5/5 |
| **TOTAL** | **64+** | **64+/64+** |

**Execution:**

```bash
flutter test test/ -v --coverage
# Expected output: 64+/64+ tests PASS, coverage >85%
```

### Integration Tests

**Scope:** Review workflow end-to-end, NLP + FSRS + amortisation

**Test Scenarios:**

1. **NLP + Matching:** Harakat stripped, Levenshtein applied, threshold checked ✓
2. **Cloze Deletion:** Card with [cloze] parsed, prompt shown, answer validated ✓
3. **Review Submission:** Card due → user answers → FSRS updated → next card ✓
4. **Amortisation:** Backlog > 50 → frozen_until calculated and applied ✓
5. **Large Deck:** 2000+ cards reviewed without crash ✓

**Execution:**

```bash
flutter test integration_test/review_flow_test.dart -v
# Expected: All scenarios PASS, no memory leaks
```

### Performance Benchmarks

**Tools:** Android Profiler (Memory, CPU), flutter_benchmark

**Metrics:**

| Operation | T1 Target | T2 Target | T3 Target | Measured |
|-----------|-----------|-----------|-----------|----------|
| Harakat strip | <0.5ms | <0.5ms | <1ms | ___ms |
| Levenshtein (100-char) | <2ms | <3ms | <5ms | ___ms |
| Text matching | <5ms | <8ms | <10ms | ___ms |
| Due cards query | <10ms | <20ms | <40ms | ___ms |
| Review submission | <50ms | <100ms | <150ms | ___ms |

**Profiling Workflow (Day 15):**

```bash
flutter run --profile -d [T3_emulator]

# In app:
# 1. Open Study screen (triggers due card query)
# 2. Enter answer (triggers text matching)
# 3. Tap score button (triggers review submission + FSRS)
# 4. Observe Memory, CPU in Profiler

# Capture screenshot of Profiler
```

---

## 📈 CODE METRICS

### Coverage Target: ≥85% for Phase 2

**File Breakdown:**

| File | LOC | Coverage Target | Type |
|------|-----|-----------------|------|
| `nlp_service.dart` | 80 | 95% | NLP logic |
| `levenshtein_calculator.dart` | 50 | 100% | Core algorithm |
| `harakat_stripper.dart` | 30 | 100% | Regex |
| `text_matcher_service.dart` | 60 | 95% | Matching |
| `cloze_parser.dart` | 60 | 95% | Parsing |
| `review_service.dart` | 80 | 90% | Query service |
| `review_repository_impl.dart` | 150 | 85% | Repository |
| `amortisation_service.dart` | 40 | 90% | Amortisation |
| `home_screen.dart` | 50 | 80% | UI |
| `review_screen.dart` | 100 | 80% | UI |
| **TOTAL** | **700** | **>85%** | |

### Code Quality Standards

- **No TODO/FIXME:** All NLP algorithm steps documented
- **Naming:** camelCase for functions, PascalCase for classes
- **Comments:** Regex explained, Levenshtein steps documented, threshold rules noted
- **Error handling:** Try-catch around database & text processing; graceful fallback
- **Logging:** NLP accuracy, review submission status, amortisation calculations

### Self-Review Checklist (Day 15)

- [ ] All code follows Dart style guide
- [ ] Comments explain "why" (not just "what")
- [ ] No unused imports or variables
- [ ] Error messages are user-friendly
- [ ] Null-safety: `?` and `!` used correctly
- [ ] Async/await: No unhandled Future exceptions
- [ ] Tests all passing; coverage >85%

---

## ✅ PHASE EXIT CRITERIA

**All items below must be checked before proceeding to Phase 3.**

### NLP Pipeline Completion

- [ ] Harakat regex [U+064B-U+065F, U+0670] implemented and tested on all 18 marks
- [ ] Levenshtein distance algorithm correct (matches expected values for 25+ test cases)
- [ ] Levenshtein ratio formula: (sum_length - distance) / sum_length
- [ ] Text matching threshold rules applied: RULE 1 (ratio ≥ 0.95), RULE 2 (ratio ≥ 0.85 && distance ≤ 2)
- [ ] **25+/25+ NLP unit tests PASS** (harakat, Levenshtein, matching)
- [ ] NLP accuracy ≥98% on test cases

### Cloze Deletion Completion

- [ ] Cloze deletion parser implemented (regex pattern `\[([^\]]+)\]`)
- [ ] Cloze prompt generation working (underscores rendered correctly)
- [ ] Cloze validation integrated with text matcher
- [ ] **10/10 cloze unit tests PASS** (parsing, prompt, validation, edge cases)
- [ ] No crashes on malformed cloze syntax

### Card Review Workflow Completion

- [ ] Due cards query returns correct results (ordered by next_review_at_unix)
- [ ] Frozen cards excluded from due query (amortisation respected)
- [ ] Review submission atomic (all-or-nothing transaction)
- [ ] Text matching applied to user answer
- [ ] FSRS update calculated correctly (S_new, D_new, R_new)
- [ ] Amortisation logic calculates frozen_until for backlog > 50
- [ ] Review record inserted; card FSRS values updated; deck stats refreshed
- [ ] **10/10 review workflow tests PASS** (E2E scenarios)
- [ ] No data loss or corruption

### FSRS Integration with Review

- [ ] Review score (q=0..5) correctly triggers FSRS multiplier
- [ ] FSRS decay curve matches expected behavior (high score → long interval)
- [ ] Difficulty update applied correctly (based on performance)
- [ ] Amortisation does not over-penalize (frozen_interval reasonable)
- [ ] Results validated against Phase 1 FSRS implementation

### UI & Navigation

- [ ] Tab navigation (Home, Study, Stats, Settings) functional
- [ ] Home screen displays deck list (from database)
- [ ] Review screen displays card + answer input + score buttons
- [ ] Cloze cards show underscores (not [brackets])
- [ ] Navigation between screens working (no crashes)
- [ ] Responsive on T1/T2/T3 devices
- [ ] **E2E integration tests PASS** (deck selection → review → next card)

### Performance & Memory

- [ ] Text matching responsive (<10ms on T3)
- [ ] Review submission fast (<150ms on T3)
- [ ] Due cards query efficient (<40ms on T3)
- [ ] Memory profiling: No leaks during review session
- [ ] Tested with 2000+ card deck; no crashes
- [ ] Startup time unchanged (still ≤3s from Phase 1)

### Code Quality & Testing

- [ ] Unit test coverage ≥85% (64+/64+ tests passing)
- [ ] Integration tests pass (E2E review flow verified)
- [ ] No TODO/FIXME comments left in code
- [ ] Code follows Dart style guide (dart analyze reports no issues)
- [ ] Error handling present for NLP & database operations
- [ ] Logging added for debugging NLP accuracy & FSRS updates

### Documentation & Commit

- [ ] Code comments explain NLP algorithm steps and threshold rules
- [ ] README.md updated with Phase 2 deliverables
- [ ] Commit message: `feat(phase2): NLP pipeline, review workflow, UI scaffolding complete`
- [ ] Git log shows atomic commits (clear messages)
- [ ] Performance benchmarks documented (text matching latency, query times)

### Sign-Off

| Item | Owner | Status | Date |
|------|-------|--------|------|
| NLP Pipeline | Developer | ✅ | EOD Week 3 |
| Review Workflow | Developer | ✅ | EOD Week 3 |
| UI Scaffolding | Developer | ✅ | EOD Week 3 |
| Unit Tests (64+/64+) | Developer | ✅ | EOD Week 3 |
| Integration Tests | Developer | ✅ | EOD Week 3 |
| Phase 2 Exit Checklist | Developer | ✅ | EOD Week 3 |

**Decision: Proceed to Phase 3?** **YES** ✅ (if all items checked)

---

## 🚀 TRANSITION TO NEXT PHASE

### What Phase 3 Depends On

Phase 3 (Audio Engine & Dual-Track Sync, Weeks 3-4) requires:
- ✅ Phase 1 database fully operational (all 11 tables, PRAGMA applied)
- ✅ Phase 2 review workflow functional (due card query, NLP matching, FSRS update)
- ✅ FSRS & amortisation logic tested and validated
- ✅ Text matching accuracy ≥98% (no blocking accuracy issues)
- ✅ Test fixtures available for Phase 3 audio testing

### Handoff Checklist

**Day 1 of Phase 3:**

- [ ] Pull latest code from git (Phase 2 commits merged)
- [ ] Verify Phase 2 exit criteria still pass (re-run unit + integration tests)
- [ ] Review Phase 3 overview in ROADMAP_PHASE_3.md
- [ ] Plan audio engine architecture (playback, recording, waveform, sync drift)
- [ ] Verify audio libraries available (flutter_sound, just_audio, record, flutter_audio_waveforms)

### Files & Artifacts Produced in Phase 2

**Code:**
- `lib/domain/usecases/nlp_service.dart`
- `lib/domain/services/levenshtein_calculator.dart`
- `lib/domain/services/harakat_stripper.dart`
- `lib/domain/usecases/text_matcher_service.dart`
- `lib/domain/usecases/cloze_parser.dart`
- `lib/domain/usecases/review_service.dart`
- `lib/data/repositories/review_repository_impl.dart`
- `lib/domain/usecases/amortisation_service.dart`
- `lib/presentation/screens/home_screen.dart`
- `lib/presentation/screens/review_screen.dart`
- `lib/presentation/widgets/home_scaffold.dart`

**Tests:**
- `test/domain/usecases/nlp_service_test.dart` (25+ cases)
- `test/domain/usecases/cloze_parser_test.dart` (10 cases)
- `test/domain/usecases/text_matching_usecase_test.dart`
- `test/data/repositories/review_repository_test.dart`
- `integration_test/review_flow_test.dart` (E2E scenarios)

**Documentation:**
- This ROADMAP_PHASE_2.md
- Performance benchmark report (text matching, review submission latencies)
- Phase 2 sign-off checklist (completed)

### Next Steps (Phase 3)

1. **Qari Audio Playback (Weeks 3-4):**
   - Load pre-bundled Qari audio (MP3/OGG)
   - Implement playback controls (play, pause, seek)
   - Verify codec compatibility (Android/iOS)

2. **User Audio Recording (Weeks 3-4):**
   - Microphone permission request
   - Record at 64kbps AAC (<2.5MB/5min)
   - Playback recorded audio

3. **Waveform Visualization (Week 4):**
   - Static waveform rendering (<50ms)
   - Display dual-track waveform (Qari reference + user recording)

4. **Audio Sync Drift Detection (Week 4):**
   - Measure onset difference between tracks
   - Target SLA: T1/T2 <100ms, T3 <300ms

---

## 📚 REFERENCES & LINKS

### Source Documents

- **PRD.md v1.6** – F004, F005, F008 feature definitions
- **LOGIC_FLOW.md v1.0** – NLP pipeline, harakat regex, Levenshtein algorithm, review workflow, amortisation
- **HALAMAN.md v1.0** – UI wireframes (Home screen, Review screen, Cloze display)
- **API_CONTRACT.md v1.0** – Repository interfaces, validation rules
- **TDD.md v1.0** – Technical architecture, tech stack
- **BLUEPRINT_ROADMAP.md v1.0** – Master implementation guide
- **ALASAN_FILE_ROADMAP_DIPECAH.txt** – Roadmap structure rationale

### External References

- **Levenshtein Distance:** https://en.wikipedia.org/wiki/Levenshtein_distance
- **Wagner-Fischer Algorithm:** https://en.wikipedia.org/wiki/Damerau%E2%80%93Levenshtein_distance
- **Unicode Arabic Marks:** https://en.wikipedia.org/wiki/Arabic_script#Diacritics
- **Flutter Text Input:** https://flutter.dev/docs/cookbook/forms/text-input
- **Dart Regex:** https://dart.dev/guides/libraries/library-tour#strings-and-regular-expressions
- **Flutter Testing:** https://flutter.dev/docs/testing

---

## 📝 VERSION HISTORY

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-08-13 | Initial roadmap – Core NLP & Review Logic (Weeks 2-3) |

---

## ✨ FINAL NOTES

Phase 2 is the **critical experience layer** – users will make their first judgments of Q-Flow based on text matching accuracy and review workflow smoothness. Get NLP right (≥98% accuracy) and review workflow solid (no crashes, no data loss), and Phase 3+ features are built on a trustworthy foundation.

**Remember:**
- NLP accuracy is non-negotiable; test ruthlessly (25+ cases, all harakat marks).
- Review workflow must be atomic; transaction bugs are catastrophic.
- UI responsiveness matters; users notice lag in text matching (<10ms target).
- Amortisation prevents burnout; adjust frozen_interval based on beta feedback.
- Documentation is part of quality; explain your regex, your threshold rules, your FSRS integration.

**Trust your plan. Build Q-Flow. Make it accurate.**

---

**END OF ROADMAP_PHASE_2.md v1.0**

*Created by: M. Arif Aulia (Solo Developer)*  
*Date: 2026-08-13*  
*Status: ✅ Ready for Week 2 Execution*
