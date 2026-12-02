import 'dart:math';

import 'route_matrix.dart';

class RoutePoint {
  final String id;
  final String name;
  final double latitude;
  final double longitude;

  const RoutePoint({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });
}

class OptimizedRoute {
  final List<RoutePoint> points;
  final double distanceKm;
  final double? durationSeconds;

  const OptimizedRoute({
    required this.points,
    required this.distanceKm,
    this.durationSeconds,
  });

  double? get durationMinutes {
    return durationSeconds == null ? null : durationSeconds! / 60;
  }
}

class RouteOptimizer {
  static const double epsilon = 0.000001;

  // =====================================
  // ODLEGLOSC HAVERSINE
  // =====================================

  static double distance(RoutePoint a, RoutePoint b) {
    const earthRadius = 6371.0;

    double toRadians(double degrees) {
      return degrees * pi / 180;
    }

    final lat1 = toRadians(a.latitude);
    final lat2 = toRadians(b.latitude);

    final deltaLat = lat2 - lat1;
    final deltaLon = toRadians(b.longitude - a.longitude);

    final h =
        pow(sin(deltaLat / 2), 2) +
        cos(lat1) * cos(lat2) * pow(sin(deltaLon / 2), 2);

    final safeH = h.toDouble().clamp(0.0, 1.0);

    return 2 * earthRadius * asin(sqrt(safeH));
  }

  // =====================================
  // KOSZT POJEDYNCZEGO POLACZENIA
  // =====================================

  static double edgeCost(
    RoutePoint a,
    RoutePoint b, {
    RouteMatrix? matrix,
    RouteCriterion criterion = RouteCriterion.distance,
  }) {
    if (matrix == null) {
      if (criterion == RouteCriterion.duration) {
        throw ArgumentError('Optymalizacja czasu wymaga macierzy tras.');
      }

      return distance(a, b) * 1000;
    }

    // Polaczenie musi miec dostepna odleglosc
    // oraz czas przemieszczania.
    if (matrix.distanceMeters(a.id, b.id) == null ||
        matrix.durationSeconds(a.id, b.id) == null) {
      return double.infinity;
    }

    return matrix.cost(a.id, b.id, criterion);
  }

  // =====================================
  // KOSZT CALEJ TRASY
  // =====================================

  static double routeCost(
    List<RoutePoint> points, {
    RouteMatrix? matrix,
    RouteCriterion criterion = RouteCriterion.distance,
  }) {
    double total = 0;

    for (var i = 0; i < points.length - 1; i++) {
      total += edgeCost(
        points[i],
        points[i + 1],
        matrix: matrix,
        criterion: criterion,
      );
    }

    return total;
  }

  static double routeDistance(List<RoutePoint> points, {RouteMatrix? matrix}) {
    return routeCost(
          points,
          matrix: matrix,
          criterion: RouteCriterion.distance,
        ) /
        1000;
  }

  static double? routeDuration(List<RoutePoint> points, {RouteMatrix? matrix}) {
    if (matrix == null) return null;

    return routeCost(
      points,
      matrix: matrix,
      criterion: RouteCriterion.duration,
    );
  }

  static OptimizedRoute _buildResult(
    List<RoutePoint> points, {
    RouteMatrix? matrix,
  }) {
    return OptimizedRoute(
      points: List<RoutePoint>.unmodifiable(points),
      distanceKm: routeDistance(points, matrix: matrix),
      durationSeconds: routeDuration(points, matrix: matrix),
    );
  }

  // =====================================
  // NEAREST NEIGHBOR
  // =====================================

  static OptimizedRoute nearestNeighbor({
    required RoutePoint start,
    required List<RoutePoint> attractions,
    RoutePoint? end,
    bool returnToStart = false,
    RouteMatrix? matrix,
    RouteCriterion criterion = RouteCriterion.distance,
  }) {
    final remaining = List<RoutePoint>.from(attractions);

    remaining.removeWhere(
      (point) =>
          point.id == start.id || (!returnToStart && point.id == end?.id),
    );

    final route = <RoutePoint>[start];
    var current = start;

    while (remaining.isNotEmpty) {
      var nearestIndex = -1;
      var nearestCost = double.infinity;

      for (var i = 0; i < remaining.length; i++) {
        final candidateCost = edgeCost(
          current,
          remaining[i],
          matrix: matrix,
          criterion: criterion,
        );

        if (candidateCost < nearestCost) {
          nearestCost = candidateCost;
          nearestIndex = i;
        }
      }

      if (nearestIndex == -1) {
        throw StateError(
          'Algorytm najblizszego sasiada '
          'nie znalazl dostepnego polaczenia.',
        );
      }

      final next = remaining.removeAt(nearestIndex);

      route.add(next);
      current = next;
    }

    if (returnToStart) {
      route.add(start);
    } else if (end != null && end.id != start.id) {
      route.add(end);
    }

    final cost = routeCost(route, matrix: matrix, criterion: criterion);

    if (!cost.isFinite) {
      throw StateError(
        'Nie udalo sie zakonczyc trasy '
        'w wybranym punkcie.',
      );
    }

    return _buildResult(route, matrix: matrix);
  }

  // =====================================
  // ALGORYTM 2-OPT
  // =====================================

  static OptimizedRoute twoOpt(
    OptimizedRoute initialRoute, {
    RouteMatrix? matrix,
    RouteCriterion criterion = RouteCriterion.distance,
  }) {
    var best = List<RoutePoint>.from(initialRoute.points);

    var bestCost = routeCost(best, matrix: matrix, criterion: criterion);

    if (best.length < 4) {
      return _buildResult(best, matrix: matrix);
    }

    var improved = true;

    while (improved) {
      improved = false;

      for (var i = 1; i < best.length - 2; i++) {
        for (var j = i + 1; j < best.length - 1; j++) {
          final candidate = <RoutePoint>[
            ...best.sublist(0, i),
            ...best.sublist(i, j + 1).reversed,
            ...best.sublist(j + 1),
          ];

          // Obliczamy koszt calej trasy.
          // Jest to konieczne dla macierzy
          // asymetrycznych.
          final candidateCost = routeCost(
            candidate,
            matrix: matrix,
            criterion: criterion,
          );

          if (candidateCost < bestCost - epsilon) {
            best = candidate;
            bestCost = candidateCost;
            improved = true;
          }
        }
      }
    }

    return _buildResult(best, matrix: matrix);
  }

  // =====================================
  // PELNA OPTYMALIZACJA TRASY
  // =====================================

  static OptimizedRoute optimize({
    required RoutePoint start,
    required List<RoutePoint> attractions,
    RoutePoint? end,
    bool returnToStart = false,
    RouteMatrix? matrix,
    RouteCriterion criterion = RouteCriterion.distance,
  }) {
    if (!returnToStart && (end == null || end.id == start.id)) {
      throw ArgumentError('Wybierz poprawny punkt koncowy.');
    }

    if (matrix == null && criterion == RouteCriterion.duration) {
      throw ArgumentError('Optymalizacja czasu wymaga macierzy tras.');
    }

    final middle = attractions.where((point) {
      return point.id != start.id && (returnToStart || point.id != end?.id);
    }).toList();

    final middleIds = middle.map((p) => p.id).toList();

    if (middleIds.toSet().length != middleIds.length) {
      throw ArgumentError('Identyfikatory atrakcji musza byc unikalne.');
    }

    final originalPoints = <RoutePoint>[
      start,
      ...middle,
      if (returnToStart) start else end!,
    ];

    final original = _buildResult(originalPoints, matrix: matrix);

    var best = twoOpt(original, matrix: matrix, criterion: criterion);

    var bestCost = routeCost(best.points, matrix: matrix, criterion: criterion);

    try {
      final nearest = nearestNeighbor(
        start: start,
        attractions: middle,
        end: returnToStart ? null : end,
        returnToStart: returnToStart,
        matrix: matrix,
        criterion: criterion,
      );

      final optimizedNearest = twoOpt(
        nearest,
        matrix: matrix,
        criterion: criterion,
      );

      final nearestCost = routeCost(
        optimizedNearest.points,
        matrix: matrix,
        criterion: criterion,
      );

      if (nearestCost < bestCost) {
        best = optimizedNearest;
        bestCost = nearestCost;
      }
    } on StateError {
      // Nearest Neighbor moze trafic w slepy zaulek.
      // Zachowujemy wynik optymalizacji
      // pierwotnej kolejnosci.
    }

    if (!bestCost.isFinite) {
      throw StateError(
        'Nie udalo sie znalezc kompletnej '
        'trasy dla wybranych atrakcji.',
      );
    }

    return best;
  }
}
