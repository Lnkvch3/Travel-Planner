import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/weighted_graph.dart';
import 'package:travel_planner/algorithms/dijkstra.dart';
import 'package:travel_planner/algorithms/a_star.dart';

void main() {
  late WeightedGraph graph;

  setUp(() {
    graph = WeightedGraph();

    graph.addEdge(from: 'A', to: 'B', weight: 4);
    graph.addEdge(from: 'A', to: 'C', weight: 2);
    graph.addEdge(from: 'B', to: 'E', weight: 7);
    graph.addEdge(from: 'B', to: 'C', weight: 5);
    graph.addEdge(from: 'B', to: 'D', weight: 6);
    graph.addEdge(from: 'C', to: 'D', weight: 2);
    graph.addEdge(from: 'D', to: 'E', weight: 3);
  });

  double heuristic(String vertex, String goal) {
    if (goal != 'E') return 0;

    const estimates = <String, double>{'A': 6, 'B': 6, 'C': 4, 'D': 2, 'E': 0};

    return estimates[vertex] ?? 0;
  }

  test('A-star znajduje najkrotsza sciezke', () {
    final result = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
      heuristic: heuristic,
    );

    expect(result.path, ['A', 'C', 'D', 'E']);
    expect(result.distance, 7.0);
    expect(result.isReachable, isTrue);
  });

  test('A-star i Dijkstra zwracaja ten sam koszt', () {
    final dijkstra = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
    );

    final aStar = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
      heuristic: heuristic,
    );

    expect(aStar.distance, dijkstra.distance);
  });

  test('A-star odwiedza mniej wierzcholkow', () {
    final dijkstra = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
    );

    final aStar = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
      heuristic: heuristic,
    );

    expect(aStar.visitedCount, lessThan(dijkstra.visitedCount));
  });

  test('Zerowa heurystyka daje wynik Dijkstry', () {
    final dijkstra = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
    );

    final aStar = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
      heuristic: (vertex, goal) => 0,
    );

    expect(aStar.distance, dijkstra.distance);
  });

  test('Start i cel sa tym samym punktem', () {
    final result = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'A',
      heuristic: heuristic,
    );

    expect(result.path, ['A']);
    expect(result.distance, 0.0);
  });

  test('Brak dostepnej sciezki', () {
    graph.addVertex('F');

    final result = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'F',
      heuristic: heuristic,
    );

    expect(result.path, isEmpty);
    expect(result.isReachable, isFalse);
  });

  test('Nieistniejacy punkt koncowy', () {
    expect(
      () => AStar.findShortestPath(
        graph: graph,
        start: 'A',
        end: 'X',
        heuristic: heuristic,
      ),
      throwsArgumentError,
    );
  });
}
