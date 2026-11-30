import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/weighted_graph.dart';
import 'package:travel_planner/algorithms/dijkstra.dart';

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

  test('Dijkstra znajduje najkrotsza sciezke', () {
    final result = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'E',
    );

    expect(result.path, ['A', 'C', 'D', 'E']);
    expect(result.distance, 7.0);
    expect(result.isReachable, isTrue);
  });

  test('Start i cel sa tym samym punktem', () {
    final result = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'A',
    );

    expect(result.path, ['A']);
    expect(result.distance, 0.0);
  });

  test('Brak polaczenia z punktem koncowym', () {
    graph.addVertex('F');

    final result = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'F',
    );

    expect(result.path, isEmpty);
    expect(result.distance, double.infinity);
    expect(result.isReachable, isFalse);
  });

  test('Graf obsluguje polaczenia jednokierunkowe', () {
    final directedGraph = WeightedGraph();

    directedGraph.addEdge(from: 'A', to: 'B', weight: 5, bidirectional: false);

    final result = Dijkstra.findShortestPath(
      graph: directedGraph,
      start: 'B',
      end: 'A',
    );

    expect(result.isReachable, isFalse);
  });

  test('Graf odrzuca ujemne wagi', () {
    expect(
      () => graph.addEdge(from: 'A', to: 'F', weight: -5),
      throwsArgumentError,
    );
  });

  test('Dijkstra odrzuca nieistniejacy punkt', () {
    expect(
      () => Dijkstra.findShortestPath(graph: graph, start: 'A', end: 'X'),
      throwsArgumentError,
    );
  });
}
