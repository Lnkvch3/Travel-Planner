class AttractionOption {
  final String id;
  final String name;
  final int durationMinutes;
  final double score;

  const AttractionOption({
    required this.id,
    required this.name,
    required this.durationMinutes,
    required this.score,
  });
}

class KnapsackResult {
  final List<AttractionOption> selectedAttractions;
  final int totalMinutes;
  final double totalScore;

  const KnapsackResult({
    required this.selectedAttractions,
    required this.totalMinutes,
    required this.totalScore,
  });
}

class Knapsack {
  static KnapsackResult optimize({
    required List<AttractionOption> attractions,
    required int availableMinutes,
  }) {
    if (availableMinutes < 0) {
      throw ArgumentError('Dostepny czas nie moze byc ujemny.');
    }

    for (final attraction in attractions) {
      if (attraction.durationMinutes <= 0) {
        throw ArgumentError('Czas zwiedzania musi byc dodatni.');
      }

      if (!attraction.score.isFinite || attraction.score < 0) {
        throw ArgumentError('Punktacja musi byc skonczona i nieujemna.');
      }
    }

    final n = attractions.length;

    // Tablica programowania dynamicznego.
    final dp = List.generate(
      n + 1,
      (_) => List<double>.filled(availableMinutes + 1, 0),
    );

    // Wyznaczanie maksymalnej punktacji.
    for (var i = 1; i <= n; i++) {
      final attraction = attractions[i - 1];

      for (var time = 0; time <= availableMinutes; time++) {
        // Wariant bez aktualnej atrakcji.
        dp[i][time] = dp[i - 1][time];

        // Wariant z aktualna atrakcja.
        if (attraction.durationMinutes <= time) {
          final withAttraction =
              attraction.score + dp[i - 1][time - attraction.durationMinutes];

          if (withAttraction > dp[i][time]) {
            dp[i][time] = withAttraction;
          }
        }
      }
    }

    // Odtworzenie wybranego zestawu atrakcji.
    final selected = <AttractionOption>[];

    var remainingTime = availableMinutes;

    for (var i = n; i > 0; i--) {
      if (dp[i][remainingTime] > dp[i - 1][remainingTime]) {
        final attraction = attractions[i - 1];

        selected.add(attraction);

        remainingTime -= attraction.durationMinutes;
      }
    }

    final selectedAttractions = selected.reversed.toList();

    return KnapsackResult(
      selectedAttractions: selectedAttractions,
      totalMinutes: selectedAttractions.fold<int>(
        0,
        (sum, attraction) => sum + attraction.durationMinutes,
      ),
      totalScore: dp[n][availableMinutes],
    );
  }
}
