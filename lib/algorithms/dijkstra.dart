import 'weighted_graph.dart';

class ShortestPathResult {
  final List<String> path;
  final double distance;
  final int visitedCount;

  const ShortestPathResult({
    required this.path,
    required this.distance,
    required this.visitedCount,
  });

  bool get isReachable => distance.isFinite;
}

class Dijkstra {
  static ShortestPathResult findShortestPath({
    required WeightedGraph graph,
    required String start,
    required String end,
  }) {
    if (!graph.containsVertex(start) || !graph.containsVertex(end)) {
      throw ArgumentError('Punkt poczatkowy lub koncowy nie istnieje.');
    }

    final distances = <String, double>{
      for (final vertex in graph.vertices) vertex: double.infinity,
    };

    final previous = <String, String>{};
    final visited = <String>{};

    distances[start] = 0;

    while (true) {
      String? current;
      double smallestDistance = double.infinity;

      // Wybieramy najblizszy nieodwiedzony wierzcholek.
      for (final vertex in graph.vertices) {
        if (!visited.contains(vertex) &&
            distances[vertex]! < smallestDistance) {
          current = vertex;
          smallestDistance = distances[vertex]!;
        }
      }

      // Brak kolejnych dostepnych wierzcholkow.
      if (current == null) {
        break;
      }

      visited.add(current);

      // Dotarlismy do celu.
      if (current == end) {
        break;
      }

      // Relaksacja krawedzi.
      for (final edge in graph.neighbors(current)) {
        if (visited.contains(edge.target)) {
          continue;
        }

        final newDistance = distances[current]! + edge.weight;

        if (newDistance < distances[edge.target]!) {
          distances[edge.target] = newDistance;
          previous[edge.target] = current;
        }
      }
    }

    // Nie istnieje polaczenie z celem.
    if (distances[end] == double.infinity) {
      return ShortestPathResult(
        path: const [],
        distance: double.infinity,
        visitedCount: visited.length,
      );
    }

    // Odtworzenie najkrotszej sciezki.
    final path = <String>[end];
    var current = end;

    while (current != start) {
      current = previous[current]!;
      path.add(current);
    }

    return ShortestPathResult(
      path: path.reversed.toList(),
      distance: distances[end]!,
      visitedCount: visited.length,
    );
  }
}
