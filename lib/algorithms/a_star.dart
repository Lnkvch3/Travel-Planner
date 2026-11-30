import 'weighted_graph.dart';
import 'dijkstra.dart';

class AStar {
  static ShortestPathResult findShortestPath({
    required WeightedGraph graph,
    required String start,
    required String end,
    required double Function(String vertex, String goal) heuristic,
  }) {
    if (!graph.containsVertex(start) || !graph.containsVertex(end)) {
      throw ArgumentError('Punkt poczatkowy lub koncowy nie istnieje.');
    }

    final openSet = <String>{start};
    final visited = <String>{};
    final previous = <String, String>{};

    // Rzeczywisty koszt dotarcia do wierzcholka.
    final gScore = <String, double>{
      for (final vertex in graph.vertices) vertex: double.infinity,
    };

    // Szacowany calkowity koszt trasy.
    final fScore = <String, double>{
      for (final vertex in graph.vertices) vertex: double.infinity,
    };

    gScore[start] = 0;
    fScore[start] = heuristic(start, end);

    while (openSet.isNotEmpty) {
      // Wybieramy wierzcholek o najmniejszym fScore.
      final current = openSet.reduce(
        (a, b) => fScore[a]! <= fScore[b]! ? a : b,
      );

      openSet.remove(current);
      visited.add(current);

      // Dotarlismy do celu.
      if (current == end) {
        final path = <String>[end];
        var vertex = end;

        while (vertex != start) {
          vertex = previous[vertex]!;
          path.add(vertex);
        }

        return ShortestPathResult(
          path: path.reversed.toList(),
          distance: gScore[end]!,
          visitedCount: visited.length,
        );
      }

      // Sprawdzamy sasiadow aktualnego wierzcholka.
      for (final edge in graph.neighbors(current)) {
        final tentativeGScore = gScore[current]! + edge.weight;

        if (tentativeGScore < gScore[edge.target]!) {
          previous[edge.target] = current;

          gScore[edge.target] = tentativeGScore;

          fScore[edge.target] = tentativeGScore + heuristic(edge.target, end);

          openSet.add(edge.target);
        }
      }
    }

    // Nie istnieje sciezka do celu.
    return ShortestPathResult(
      path: const [],
      distance: double.infinity,
      visitedCount: visited.length,
    );
  }
}
