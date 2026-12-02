import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/route_optimizer.dart';
import 'package:travel_planner/algorithms/route_matrix.dart';

void main() {
  const a = RoutePoint(id: 'a', name: 'A', latitude: 50, longitude: 14);

  const b = RoutePoint(id: 'b', name: 'B', latitude: 50.01, longitude: 14);

  const c = RoutePoint(id: 'c', name: 'C', latitude: 50.02, longitude: 14);

  const d = RoutePoint(id: 'd', name: 'D', latitude: 50.03, longitude: 14);

  late RouteMatrix matrix;

  setUp(() {
    matrix = RouteMatrix(
      pointIds: ['a', 'b', 'c', 'd'],
      distances: [
        [0, 100, 300, 500],
        [100, 0, 100, 400],
        [300, 100, 0, 100],
        [500, 400, 100, 0],
      ],
      durations: [
        [0, 300, 60, 500],
        [300, 0, 60, 60],
        [60, 60, 0, 300],
        [500, 60, 300, 0],
      ],
      profile: 'driving-car',
    );
  });

  List<String> ids(OptimizedRoute route) {
    return route.points.map((point) => point.id).toList();
  }

  test('Optymalizacja wedlug odleglosci drogowej', () {
    final result = RouteOptimizer.optimize(
      start: a,
      attractions: [b, c],
      end: d,
      matrix: matrix,
      criterion: RouteCriterion.distance,
    );

    expect(ids(result), ['a', 'b', 'c', 'd']);
    expect(result.distanceKm, closeTo(0.3, 0.000001));
    expect(result.durationSeconds, 660);
  });

  test('Optymalizacja wedlug czasu przejazdu', () {
    final result = RouteOptimizer.optimize(
      start: a,
      attractions: [b, c],
      end: d,
      matrix: matrix,
      criterion: RouteCriterion.duration,
    );

    expect(ids(result), ['a', 'c', 'b', 'd']);
    expect(result.durationSeconds, 180);
    expect(result.durationMinutes, 3);
    expect(result.distanceKm, closeTo(0.8, 0.000001));
  });

  test('Nearest Neighbor korzysta z macierzy', () {
    final result = RouteOptimizer.nearestNeighbor(
      start: a,
      attractions: [b, c],
      end: d,
      matrix: matrix,
      criterion: RouteCriterion.duration,
    );

    expect(ids(result), ['a', 'c', 'b', 'd']);
  });

  test('Trasa zamknieta zachowuje punkt startowy', () {
    final result = RouteOptimizer.optimize(
      start: a,
      attractions: [b, c, d],
      returnToStart: true,
      matrix: matrix,
    );

    expect(result.points.first.id, 'a');
    expect(result.points.last.id, 'a');
    expect(result.points.length, 5);

    expect(result.points.sublist(1, 4).map((p) => p.id).toSet(), {
      'b',
      'c',
      'd',
    });
  });

  test('2-opt uwzglednia asymetrie wewnetrznych krawedzi', () {
    final asymmetric = RouteMatrix(
      pointIds: ['a', 'b', 'c', 'd'],
      distances: [
        [0, 10, 1, 50],
        [50, 0, 1, 1],
        [50, 100, 0, 10],
        [50, 50, 50, 0],
      ],
      durations: [
        [0, 10, 1, 50],
        [50, 0, 1, 1],
        [50, 100, 0, 10],
        [50, 50, 50, 0],
      ],
      profile: 'driving-car',
    );

    const initial = OptimizedRoute(points: [a, b, c, d], distanceKm: 0.021);

    final result = RouteOptimizer.twoOpt(initial, matrix: asymmetric);

    expect(ids(result), ['a', 'b', 'c', 'd']);
    expect(result.distanceKm, closeTo(0.021, 0.000001));
  });

  test('2-opt poprawia trase asymetryczna', () {
    final asymmetric = RouteMatrix(
      pointIds: ['a', 'b', 'c', 'd'],
      distances: [
        [0, 100, 10, 500],
        [500, 0, 100, 10],
        [500, 10, 0, 100],
        [500, 500, 500, 0],
      ],
      durations: [
        [0, 100, 10, 500],
        [500, 0, 100, 10],
        [500, 10, 0, 100],
        [500, 500, 500, 0],
      ],
      profile: 'driving-car',
    );

    const initial = OptimizedRoute(points: [a, b, c, d], distanceKm: 0.3);

    final result = RouteOptimizer.twoOpt(initial, matrix: asymmetric);

    expect(ids(result), ['a', 'c', 'b', 'd']);
    expect(result.distanceKm, closeTo(0.03, 0.000001));
  });

  test('Algorytm omija niedostepne polaczenie', () {
    final disconnected = RouteMatrix(
      pointIds: ['a', 'b', 'c', 'd'],
      distances: [
        [0, null, 100, 500],
        [100, 0, 100, 100],
        [100, 100, 0, 100],
        [500, 100, 100, 0],
      ],
      durations: [
        [0, null, 60, 300],
        [60, 0, 60, 60],
        [60, 60, 0, 60],
        [300, 60, 60, 0],
      ],
      profile: 'foot-walking',
    );

    final result = RouteOptimizer.optimize(
      start: a,
      attractions: [b, c],
      end: d,
      matrix: disconnected,
    );

    expect(ids(result), ['a', 'c', 'b', 'd']);
    expect(result.distanceKm, closeTo(0.3, 0.000001));
  });

  test('Brak kompletnej trasy powoduje StateError', () {
    final disconnected = RouteMatrix(
      pointIds: ['a', 'b'],
      distances: [
        [0, null],
        [null, 0],
      ],
      durations: [
        [0, null],
        [null, 0],
      ],
      profile: 'foot-walking',
    );

    expect(
      () => RouteOptimizer.optimize(
        start: a,
        attractions: [],
        end: b,
        matrix: disconnected,
      ),
      throwsStateError,
    );
  });

  test('Optymalizacja czasu bez macierzy jest odrzucana', () {
    expect(
      () => RouteOptimizer.optimize(
        start: a,
        attractions: [b, c],
        end: d,
        criterion: RouteCriterion.duration,
      ),
      throwsArgumentError,
    );
  });

  test('Zachowanie poprawnej trasy gdy NN trafia w slepy zaulek', () {
    final deadEnd = RouteMatrix(
      pointIds: ['a', 'b', 'c', 'd'],
      distances: [
        [0, 1, 10, null],
        [null, 0, null, 10],
        [null, 10, 0, null],
        [null, null, null, 0],
      ],
      durations: [
        [0, 1, 10, null],
        [null, 0, null, 10],
        [null, 10, 0, null],
        [null, null, null, 0],
      ],
      profile: 'driving-car',
    );

    final result = RouteOptimizer.optimize(
      start: a,
      attractions: [c, b],
      end: d,
      matrix: deadEnd,
    );

    expect(ids(result), ['a', 'c', 'b', 'd']);
    expect(result.distanceKm, closeTo(0.03, 0.000001));
  });
}
