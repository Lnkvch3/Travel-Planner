import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/route_optimizer.dart';

void main() {
  const hotel = RoutePoint(
    id: 'hotel',
    name: 'Hotel',
    latitude: 50.0830,
    longitude: 14.4230,
  );

  const castle = RoutePoint(
    id: 'castle',
    name: 'Zamek na Hradczanach',
    latitude: 50.0911,
    longitude: 14.4016,
  );

  const bridge = RoutePoint(
    id: 'bridge',
    name: 'Most Karola',
    latitude: 50.0865,
    longitude: 14.4114,
  );

  const square = RoutePoint(
    id: 'square',
    name: 'Rynek Staromiejski',
    latitude: 50.0870,
    longitude: 14.4208,
  );

  const museum = RoutePoint(
    id: 'museum',
    name: 'Muzeum Narodowe',
    latitude: 50.0794,
    longitude: 14.4300,
  );

  final attractions = [castle, bridge, square, museum];

  test('Trasa A-A wraca do punktu startowego', () {
    final result = RouteOptimizer.optimize(
      start: hotel,
      attractions: attractions,
      returnToStart: true,
    );

    expect(result.points.first.id, 'hotel');
    expect(result.points.last.id, 'hotel');
    expect(result.points.length, 6);
    expect(result.distanceKm, greaterThan(0));
  });

  test('Trasa A-B kończy się w wybranym punkcie', () {
    final result = RouteOptimizer.optimize(
      start: hotel,
      attractions: [castle, bridge, square],
      end: museum,
    );

    expect(result.points.first.id, 'hotel');
    expect(result.points.last.id, 'museum');
    expect(result.points.length, 5);
  });

  test('2-opt nie pogarsza trasy początkowej', () {
    final initial = RouteOptimizer.nearestNeighbor(
      start: hotel,
      attractions: attractions,
      returnToStart: true,
    );

    final optimized = RouteOptimizer.twoOpt(initial);

    expect(
      optimized.distanceKm,
      lessThanOrEqualTo(initial.distanceKm + 0.000001),
    );
  });

  test('Każda atrakcja jest odwiedzona raz', () {
    final result = RouteOptimizer.optimize(
      start: hotel,
      attractions: attractions,
      returnToStart: true,
    );

    final visited = result.points
        .sublist(1, result.points.length - 1)
        .map((point) => point.id)
        .toList();

    expect(visited.toSet().length, attractions.length);

    for (final attraction in attractions) {
      expect(visited, contains(attraction.id));
    }
  });
  test('Haversine poprawnie oblicza odleglosc', () {
    const a = RoutePoint(id: 'a', name: 'A', latitude: 0, longitude: 0);

    const b = RoutePoint(id: 'b', name: 'B', latitude: 0, longitude: 1);

    expect(RouteOptimizer.distance(a, b), closeTo(111.195, 0.01));
  });

  test('Odleglosc od tego samego punktu wynosi zero', () {
    expect(RouteOptimizer.distance(hotel, hotel), closeTo(0, 0.000001));
  });

  test('Optymalizacja A-A nie pogarsza pierwotnej trasy', () {
    final originalDistance = RouteOptimizer.routeDistance([
      hotel,
      ...attractions,
      hotel,
    ]);

    final result = RouteOptimizer.optimize(
      start: hotel,
      attractions: attractions,
      returnToStart: true,
    );

    expect(result.distanceKm, lessThanOrEqualTo(originalDistance + 0.000001));
  });

  test('Optymalizacja A-B nie pogarsza pierwotnej trasy', () {
    final originalDistance = RouteOptimizer.routeDistance([
      hotel,
      castle,
      bridge,
      square,
      museum,
    ]);

    final result = RouteOptimizer.optimize(
      start: hotel,
      attractions: [castle, bridge, square],
      end: museum,
    );

    expect(result.distanceKm, lessThanOrEqualTo(originalDistance + 0.000001));
  });
}
