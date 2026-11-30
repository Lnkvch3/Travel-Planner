import 'dart:math';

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

  const OptimizedRoute({required this.points, required this.distanceKm});
}

class RouteOptimizer {
  // Odległość między współrzędnymi GPS.
  // Wykorzystujemy wzór Haversine.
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

  // Długość całej trasy.
  static double routeDistance(List<RoutePoint> points) {
    if (points.length < 2) return 0;

    double total = 0;

    for (var i = 0; i < points.length - 1; i++) {
      total += distance(points[i], points[i + 1]);
    }

    return total;
  }

  // Algorytm najbliższego sąsiada.
  // Zaczynamy w punkcie startowym.
  static OptimizedRoute nearestNeighbor({
    required RoutePoint start,
    required List<RoutePoint> attractions,
    RoutePoint? end,
    bool returnToStart = false,
  }) {
    final remaining = List<RoutePoint>.from(attractions);

    // Punkt startowy nie może być ponownie
    // traktowany jako atrakcja do odwiedzenia.
    remaining.removeWhere((p) => p.id == start.id);

    if (end != null) {
      remaining.removeWhere((p) => p.id == end.id);
    }

    final route = <RoutePoint>[start];
    var current = start;

    while (remaining.isNotEmpty) {
      var nearestIndex = 0;
      var nearestDistance = distance(current, remaining[0]);

      for (var i = 1; i < remaining.length; i++) {
        final candidateDistance = distance(current, remaining[i]);

        if (candidateDistance < nearestDistance) {
          nearestDistance = candidateDistance;
          nearestIndex = i;
        }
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

    return OptimizedRoute(points: route, distanceKm: routeDistance(route));
  }

  // Algorytm 2-opt.
  // Zachowujemy punkt początkowy i końcowy.

  static OptimizedRoute twoOpt(OptimizedRoute initialRoute) {
    var best = List<RoutePoint>.from(initialRoute.points);

    if (best.length < 4) {
      return OptimizedRoute(points: best, distanceKm: routeDistance(best));
    }

    var improved = true;

    while (improved) {
      improved = false;

      for (var i = 1; i < best.length - 2; i++) {
        for (var j = i + 1; j < best.length - 1; j++) {
          final a = best[i - 1];
          final b = best[i];
          final c = best[j];
          final d = best[j + 1];

          final oldDistance = distance(a, b) + distance(c, d);

          final newDistance = distance(a, c) + distance(b, d);

          if (newDistance < oldDistance - 0.000001) {
            best = [
              ...best.sublist(0, i),
              ...best.sublist(i, j + 1).reversed,
              ...best.sublist(j + 1),
            ];

            improved = true;
          }
        }
      }
    }

    return OptimizedRoute(points: best, distanceKm: routeDistance(best));
  }

  // Pełna optymalizacja:
  // Nearest Neighbor + 2-opt.
  // Pełna optymalizacja:
  // Nearest Neighbor + 2-opt.
  // Porównanie dwóch wariantów trasy.
  static OptimizedRoute optimize({
    required RoutePoint start,
    required List<RoutePoint> attractions,
    RoutePoint? end,
    bool returnToStart = false,
  }) {
    if (!returnToStart && (end == null || end.id == start.id)) {
      throw ArgumentError('Wybierz poprawny punkt końcowy.');
    }

    final middle = attractions.where((point) {
      return point.id != start.id && (returnToStart || point.id != end?.id);
    }).toList();

    final originalPoints = <RoutePoint>[
      start,
      ...middle,
      if (returnToStart) start else end!,
    ];

    final original = OptimizedRoute(
      points: originalPoints,
      distanceKm: routeDistance(originalPoints),
    );

    final nearest = nearestNeighbor(
      start: start,
      attractions: middle,
      end: returnToStart ? null : end,
      returnToStart: returnToStart,
    );

    final optimizedOriginal = twoOpt(original);
    final optimizedNearest = twoOpt(nearest);

    return optimizedOriginal.distanceKm <= optimizedNearest.distanceKm
        ? optimizedOriginal
        : optimizedNearest;
  }
}
