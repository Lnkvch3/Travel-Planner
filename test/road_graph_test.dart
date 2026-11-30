import 'package:flutter_test/flutter_test.dart';

import 'package:travel_planner/algorithms/road_graph.dart';
import 'package:travel_planner/algorithms/dijkstra.dart';
import 'package:travel_planner/algorithms/a_star.dart';

void main() {
  late RoadGraph graph;

  setUp(() {
    graph = RoadGraph();

    graph.addNode(const RoadNode(id: 'A', latitude: 50.080, longitude: 14.400));

    graph.addNode(const RoadNode(id: 'B', latitude: 50.081, longitude: 14.400));

    graph.addNode(const RoadNode(id: 'C', latitude: 50.081, longitude: 14.401));

    graph.addNode(const RoadNode(id: 'D', latitude: 50.080, longitude: 14.401));

    graph.addRoad(from: 'A', to: 'B');
    graph.addRoad(from: 'B', to: 'C');
    graph.addRoad(from: 'C', to: 'D');
    graph.addRoad(from: 'D', to: 'A');
  });

  test('Graf przechowuje wspolrzedne wezlow', () {
    expect(graph.nodes.length, 4);
    expect(graph.getNode('A').latitude, 50.080);
    expect(graph.getNode('A').longitude, 14.400);
  });

  test('Odleglosc tego samego punktu wynosi zero', () {
    expect(graph.distanceBetween('A', 'A'), 0);
  });

  test('Odleglosc geograficzna jest poprawna', () {
    final distance = RoadGraph.distanceMeters(0, 0, 0, 1);

    expect(distance, closeTo(111195, 1));
  });

  test('Droga ma poprawna wage', () {
    final edge = graph.neighbors('A').firstWhere((edge) => edge.target == 'B');

    expect(edge.weight, closeTo(graph.distanceBetween('A', 'B'), 0.001));
  });

  test('Wyszukiwanie najblizszego wezla', () {
    final nearest = graph.findNearestNode(
      latitude: 50.08001,
      longitude: 14.40001,
    );

    expect(nearest?.id, 'A');
  });

  test('Pusty graf nie ma najblizszego wezla', () {
    final emptyGraph = RoadGraph();

    expect(
      emptyGraph.findNearestNode(latitude: 50.080, longitude: 14.400),
      isNull,
    );
  });

  test('Graf odrzuca niepoprawne wspolrzedne', () {
    expect(
      () =>
          graph.addNode(const RoadNode(id: 'X', latitude: 100, longitude: 14)),
      throwsArgumentError,
    );
  });

  test('Graf obsluguje drogi jednokierunkowe', () {
    final directedGraph = RoadGraph();

    directedGraph.addNode(graph.getNode('A'));
    directedGraph.addNode(graph.getNode('B'));

    directedGraph.addRoad(from: 'A', to: 'B', bidirectional: false);

    expect(directedGraph.neighbors('A').length, 1);
    expect(directedGraph.neighbors('B'), isEmpty);
  });

  test('Dijkstra wyznacza trase w grafie drogowym', () {
    final result = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'C',
    );

    expect(result.isReachable, isTrue);
    expect(result.path.first, 'A');
    expect(result.path.last, 'C');
    expect(result.distance, greaterThan(0));
  });

  test('A* i Dijkstra zwracaja taki sam koszt trasy', () {
    final dijkstra = Dijkstra.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'C',
    );

    final aStar = AStar.findShortestPath(
      graph: graph,
      start: 'A',
      end: 'C',
      heuristic: graph.heuristic,
    );

    expect(aStar.isReachable, isTrue);

    expect(aStar.distance, closeTo(dijkstra.distance, 0.001));
  });
}
