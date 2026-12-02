enum RouteCriterion { distance, duration }

class RouteMatrix {
  final List<String> pointIds;
  final List<List<double?>> distances;
  final List<List<double?>> durations;
  final String profile;

  late final Map<String, int> _indexById;

  RouteMatrix({
    required List<String> pointIds,
    required List<List<double?>> distances,
    required List<List<double?>> durations,
    required this.profile,
  }) : pointIds = List.unmodifiable(pointIds),
       distances = List.unmodifiable(
         distances.map((row) => List<double?>.unmodifiable(row)),
       ),
       durations = List.unmodifiable(
         durations.map((row) => List<double?>.unmodifiable(row)),
       ) {
    if (pointIds.isEmpty) {
      throw ArgumentError('Macierz nie może być pusta.');
    }

    if (pointIds.toSet().length != pointIds.length) {
      throw ArgumentError('Identyfikatory punktów muszą być unikalne.');
    }

    _validateMatrix(this.distances);
    _validateMatrix(this.durations);

    _indexById = {
      for (var i = 0; i < this.pointIds.length; i++) this.pointIds[i]: i,
    };
  }

  void _validateMatrix(List<List<double?>> matrix) {
    if (matrix.length != pointIds.length) {
      throw ArgumentError('Nieprawidłowy rozmiar macierzy.');
    }

    for (final row in matrix) {
      if (row.length != pointIds.length) {
        throw ArgumentError('Macierz musi być kwadratowa.');
      }

      for (final value in row) {
        if (value != null && (!value.isFinite || value < 0)) {
          throw ArgumentError('Nieprawidłowa wartość macierzy.');
        }
      }
    }
  }

  factory RouteMatrix.fromJson({
    required List<String> pointIds,
    required Map<String, dynamic> json,
  }) {
    List<List<double?>> parseMatrix(dynamic value) {
      return (value as List).map((row) {
        return (row as List).map<double?>((cell) {
          return cell == null ? null : (cell as num).toDouble();
        }).toList();
      }).toList();
    }

    if (json['locations_count'] != pointIds.length) {
      throw const FormatException('Niezgodna liczba lokalizacji.');
    }

    if (json['distance_unit'] != 'm' || json['duration_unit'] != 's') {
      throw const FormatException('Nieprawidłowe jednostki macierzy.');
    }

    return RouteMatrix(
      pointIds: pointIds,
      distances: parseMatrix(json['distances']),
      durations: parseMatrix(json['durations']),
      profile: json['profile'] as String,
    );
  }

  int _getIndex(String id) {
    final index = _indexById[id];

    if (index == null) {
      throw ArgumentError('Nieznany punkt: $id');
    }

    return index;
  }

  double? distanceMeters(String fromId, String toId) {
    return distances[_getIndex(fromId)][_getIndex(toId)];
  }

  double? durationSeconds(String fromId, String toId) {
    return durations[_getIndex(fromId)][_getIndex(toId)];
  }

  double cost(String fromId, String toId, RouteCriterion criterion) {
    final value = switch (criterion) {
      RouteCriterion.distance => distanceMeters(fromId, toId),
      RouteCriterion.duration => durationSeconds(fromId, toId),
    };

    return value ?? double.infinity;
  }

  double totalCost(List<String> routeIds, RouteCriterion criterion) {
    double total = 0;

    for (var i = 0; i < routeIds.length - 1; i++) {
      total += cost(routeIds[i], routeIds[i + 1], criterion);
    }

    return total;
  }
}
