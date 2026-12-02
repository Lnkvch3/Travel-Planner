import 'knapsack.dart';
import 'route_matrix.dart';
import 'route_optimizer.dart';

class DayPlanResult {
  final List<AttractionOption> selectedAttractions;
  final List<RoutePoint> route;
  final int visitMinutes;
  final double travelSeconds;
  final double distanceKm;
  final double totalScore;
  final int availableMinutes;

  const DayPlanResult({
    required this.selectedAttractions,
    required this.route,
    required this.visitMinutes,
    required this.travelSeconds,
    required this.distanceKm,
    required this.totalScore,
    required this.availableMinutes,
  });

  double get travelMinutes => travelSeconds / 60;

  double get totalMinutes => visitMinutes + travelMinutes;

  double get remainingMinutes => availableMinutes - totalMinutes;

  bool get isFeasible =>
      visitMinutes * 60 + travelSeconds <= availableMinutes * 60;
}

class DayPlanOptimizer {
  static const double epsilon = 0.000001;

  static DayPlanResult optimize({
    required List<AttractionOption> attractions,
    required List<RoutePoint> points,
    required RouteMatrix matrix,
    required int availableMinutes,
    required RoutePoint start,
    RoutePoint? end,
    bool returnToStart = true,
  }) {
    // =====================================
    // WALIDACJA DANYCH
    // =====================================

    if (availableMinutes < 0) {
      throw ArgumentError('Dostepny czas nie moze byc ujemny.');
    }

    if (!returnToStart && (end == null || end.id == start.id)) {
      throw ArgumentError('Wybierz poprawny punkt koncowy.');
    }

    final attractionIds = attractions.map((a) => a.id).toList();

    if (attractionIds.toSet().length != attractionIds.length) {
      throw ArgumentError('Identyfikatory atrakcji musza byc unikalne.');
    }

    final pointIds = points.map((p) => p.id).toList();

    if (pointIds.toSet().length != pointIds.length) {
      throw ArgumentError('Identyfikatory punktow musza byc unikalne.');
    }

    final pointsById = {
      for (final point in points) point.id: point,
      start.id: start,
      ?end?.id: ?end,
    };

    final matrixIds = matrix.pointIds.toSet();

    if (!matrixIds.contains(start.id) ||
        (!returnToStart && !matrixIds.contains(end!.id))) {
      throw ArgumentError('Brak punktu startowego lub koncowego w macierzy.');
    }

    for (final attraction in attractions) {
      if (attraction.durationMinutes <= 0) {
        throw ArgumentError('Czas zwiedzania musi byc dodatni.');
      }

      if (!attraction.score.isFinite || attraction.score < 0) {
        throw ArgumentError('Punktacja musi byc skonczona i nieujemna.');
      }

      if (!pointsById.containsKey(attraction.id) ||
          !matrixIds.contains(attraction.id)) {
        throw ArgumentError('Brak danych lokalizacji: ${attraction.id}');
      }
    }

    // =====================================
    // ATRAKCJE OBOWIAZKOWE
    // =====================================

    final mandatory = attractions.where((attraction) {
      return attraction.id == start.id ||
          (!returnToStart && attraction.id == end?.id);
    }).toList();

    final optional = attractions.where((attraction) {
      return attraction.id != start.id &&
          (returnToStart || attraction.id != end?.id);
    }).toList();

    final mandatoryMinutes = mandatory.fold<int>(
      0,
      (sum, attraction) => sum + attraction.durationMinutes,
    );

    if (mandatoryMinutes > availableMinutes) {
      throw StateError('Obowiazkowe atrakcje przekraczaja limit czasu.');
    }

    // =====================================
    // OCENA DOWOLNEGO ZESTAWU ATRAKCJI
    // =====================================

    DayPlanResult? evaluate(List<AttractionOption> selected) {
      final allSelected = [...mandatory, ...selected];

      final visitMinutes = allSelected.fold<int>(
        0,
        (sum, attraction) => sum + attraction.durationMinutes,
      );

      final totalScore = allSelected.fold<double>(
        0,
        (sum, attraction) => sum + attraction.score,
      );

      OptimizedRoute optimized;

      if (selected.isEmpty && returnToStart) {
        optimized = OptimizedRoute(
          points: [start],
          distanceKm: 0,
          durationSeconds: 0,
        );
      } else {
        try {
          optimized = RouteOptimizer.optimize(
            start: start,
            attractions: selected.map((attraction) {
              return pointsById[attraction.id]!;
            }).toList(),
            end: returnToStart ? null : end,
            returnToStart: returnToStart,
            matrix: matrix,
            criterion: RouteCriterion.duration,
          );
        } on StateError {
          return null;
        }
      }

      final travelSeconds = optimized.durationSeconds;

      if (travelSeconds == null ||
          !travelSeconds.isFinite ||
          !optimized.distanceKm.isFinite) {
        return null;
      }

      final selectedById = {
        for (final attraction in allSelected) attraction.id: attraction,
      };

      final orderedAttractions = <AttractionOption>[];
      final visitedIds = <String>{};

      for (final point in optimized.points) {
        final attraction = selectedById[point.id];

        if (attraction != null && visitedIds.add(point.id)) {
          orderedAttractions.add(attraction);
        }
      }

      return DayPlanResult(
        selectedAttractions: List.unmodifiable(orderedAttractions),
        route: List.unmodifiable(optimized.points),
        visitMinutes: visitMinutes,
        travelSeconds: travelSeconds,
        distanceKm: optimized.distanceKm,
        totalScore: totalScore,
        availableMinutes: availableMinutes,
      );
    }

    // =====================================
    // POROWNYWANIE PLANOW
    // =====================================

    bool isBetter(DayPlanResult candidate, DayPlanResult current) {
      if (candidate.totalScore > current.totalScore + epsilon) {
        return true;
      }

      if ((candidate.totalScore - current.totalScore).abs() <= epsilon) {
        return candidate.totalMinutes < current.totalMinutes - epsilon;
      }

      return false;
    }

    // =====================================
    // ETAP 1: KLASYCZNY KNAPSACK
    // =====================================

    final initial = Knapsack.optimize(
      attractions: optional,
      availableMinutes: availableMinutes - mandatoryMinutes,
    );

    var selected = List<AttractionOption>.from(initial.selectedAttractions);

    var current = evaluate(selected);

    // =====================================
    // ETAP 2: NAPRAWA PLANU
    // =====================================

    while (current == null || !current.isFeasible) {
      if (selected.isEmpty) {
        throw StateError(
          'Nie znaleziono planu mieszczacego sie '
          'w dostepnym czasie.',
        );
      }

      List<AttractionOption>? bestRemoval;
      DayPlanResult? bestRemovalResult;

      for (var i = 0; i < selected.length; i++) {
        final candidate = [
          ...selected.sublist(0, i),
          ...selected.sublist(i + 1),
        ];

        final evaluated = evaluate(candidate);

        if (evaluated == null) continue;

        final best = bestRemovalResult;

        if (best == null ||
            (evaluated.isFeasible && !best.isFeasible) ||
            (evaluated.isFeasible &&
                best.isFeasible &&
                isBetter(evaluated, best)) ||
            (!evaluated.isFeasible &&
                !best.isFeasible &&
                evaluated.totalMinutes < best.totalMinutes)) {
          bestRemoval = candidate;
          bestRemovalResult = evaluated;
        }
      }

      if (bestRemoval != null) {
        selected = bestRemoval;
        current = bestRemovalResult;
      } else {
        // Gdy wszystkie sprawdzone warianty sa
        // niedostepne, usuwamy atrakcje o najmniejszej
        // punktacji na minute zwiedzania.

        selected.sort((a, b) {
          final ratioA = a.score / a.durationMinutes;

          final ratioB = b.score / b.durationMinutes;

          return ratioA.compareTo(ratioB);
        });

        selected.removeAt(0);

        current = evaluate(selected);
      }
    }

    // =====================================
    // ETAP 3: UZUPELNIANIE PLANU
    // =====================================

    var bestPlan = current;

    while (true) {
      final selectedIds = selected.map((a) => a.id).toSet();

      AttractionOption? bestAddition;
      DayPlanResult? bestAdditionResult;

      for (final attraction in optional) {
        if (selectedIds.contains(attraction.id)) {
          continue;
        }

        final candidate = [...selected, attraction];

        final evaluated = evaluate(candidate);

        if (evaluated == null ||
            !evaluated.isFeasible ||
            !isBetter(evaluated, bestPlan)) {
          continue;
        }

        if (bestAdditionResult == null ||
            isBetter(evaluated, bestAdditionResult)) {
          bestAddition = attraction;
          bestAdditionResult = evaluated;
        }
      }

      if (bestAddition == null || bestAdditionResult == null) {
        break;
      }

      selected.add(bestAddition);
      bestPlan = bestAdditionResult;
    }

    return bestPlan;
  }
}
