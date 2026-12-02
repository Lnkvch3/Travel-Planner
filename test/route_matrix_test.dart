import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/route_matrix.dart';

void main() {
  late RouteMatrix matrix;

  setUp(() {
    matrix = RouteMatrix(
      pointIds: ['bridge', 'castle', 'square'],
      distances: [
        [0, 1415.3, 912.73],
        [1415.3, 0, 1780.43],
        [912.73, 1780.43, 0],
      ],
      durations: [
        [0, 1018.99, 657.14],
        [1018.99, 0, 1281.87],
        [657.14, 1281.87, 0],
      ],
      profile: 'foot-walking',
    );
  });

  test('Poprawny odczyt odleglosci', () {
    expect(matrix.distanceMeters('bridge', 'castle'), closeTo(1415.3, 0.001));
  });

  test('Poprawny odczyt czasu przejscia', () {
    expect(matrix.durationSeconds('bridge', 'square'), closeTo(657.14, 0.001));
  });

  test('Odleglosc i czas do tego samego punktu wynosza zero', () {
    expect(matrix.distanceMeters('bridge', 'bridge'), 0);
    expect(matrix.durationSeconds('bridge', 'bridge'), 0);
  });

  test('Poprawne obliczenie dlugosci trasy A-B', () {
    final result = matrix.totalCost([
      'bridge',
      'castle',
      'square',
    ], RouteCriterion.distance);

    expect(result, closeTo(3195.73, 0.001));
  });

  test('Poprawne obliczenie czasu trasy A-A', () {
    final result = matrix.totalCost([
      'bridge',
      'castle',
      'square',
      'bridge',
    ], RouteCriterion.duration);

    expect(result, closeTo(2958.0, 0.001));
  });

  test('Obsluga macierzy asymetrycznej', () {
    final asymmetric = RouteMatrix(
      pointIds: ['a', 'b'],
      distances: [
        [0, 100],
        [250, 0],
      ],
      durations: [
        [0, 60],
        [150, 0],
      ],
      profile: 'driving-car',
    );

    expect(asymmetric.distanceMeters('a', 'b'), 100);
    expect(asymmetric.distanceMeters('b', 'a'), 250);

    expect(asymmetric.durationSeconds('a', 'b'), 60);
    expect(asymmetric.durationSeconds('b', 'a'), 150);
  });

  test('Obsluga niedostepnego polaczenia', () {
    final disconnected = RouteMatrix(
      pointIds: ['a', 'b'],
      distances: [
        [0, null],
        [100, 0],
      ],
      durations: [
        [0, null],
        [60, 0],
      ],
      profile: 'foot-walking',
    );

    expect(disconnected.distanceMeters('a', 'b'), isNull);

    expect(
      disconnected.cost('a', 'b', RouteCriterion.distance),
      double.infinity,
    );

    expect(
      disconnected.totalCost(['a', 'b'], RouteCriterion.duration),
      double.infinity,
    );
  });

  test('Odrzucenie nieznanego identyfikatora', () {
    expect(
      () => matrix.distanceMeters('bridge', 'unknown'),
      throwsArgumentError,
    );
  });

  test('Odrzucenie nieprawidlowego rozmiaru macierzy', () {
    expect(
      () => RouteMatrix(
        pointIds: ['a', 'b'],
        distances: [
          [0],
          [100, 0],
        ],
        durations: [
          [0, 60],
          [60, 0],
        ],
        profile: 'foot-walking',
      ),
      throwsArgumentError,
    );
  });

  test('Odrzucenie powtarzajacych sie identyfikatorow', () {
    expect(
      () => RouteMatrix(
        pointIds: ['a', 'a'],
        distances: [
          [0, 100],
          [100, 0],
        ],
        durations: [
          [0, 60],
          [60, 0],
        ],
        profile: 'foot-walking',
      ),
      throwsArgumentError,
    );
  });

  test('Poprawne parsowanie odpowiedzi JSON z backendu', () {
    final parsed = RouteMatrix.fromJson(
      pointIds: ['a', 'b'],
      json: {
        'distances': [
          [0, 100.5],
          [200, 0],
        ],
        'durations': [
          [0, 60],
          [120.5, 0],
        ],
        'distance_unit': 'm',
        'duration_unit': 's',
        'profile': 'foot-walking',
        'locations_count': 2,
      },
    );

    expect(parsed.distanceMeters('a', 'b'), 100.5);
    expect(parsed.durationSeconds('b', 'a'), 120.5);
    expect(parsed.profile, 'foot-walking');
  });

  test('Odrzucenie niezgodnych jednostek', () {
    expect(
      () => RouteMatrix.fromJson(
        pointIds: ['a', 'b'],
        json: {
          'locations_count': 2,
          'distance_unit': 'km',
          'duration_unit': 's',
        },
      ),
      throwsFormatException,
    );
  });
}
