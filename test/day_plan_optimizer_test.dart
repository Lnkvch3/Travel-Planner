import 'package:flutter_test/flutter_test.dart';

import 'package:travel_planner/algorithms/day_plan_optimizer.dart';
import 'package:travel_planner/algorithms/knapsack.dart';
import 'package:travel_planner/algorithms/route_matrix.dart';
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
    name: 'Zamek Praski',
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

  const points = [hotel, castle, bridge, square];

  const attractions = [
    AttractionOption(
      id: 'castle',
      name: 'Zamek Praski',
      durationMinutes: 120,
      score: 95,
    ),
    AttractionOption(
      id: 'bridge',
      name: 'Most Karola',
      durationMinutes: 30,
      score: 85,
    ),
    AttractionOption(
      id: 'square',
      name: 'Rynek Staromiejski',
      durationMinutes: 60,
      score: 90,
    ),
  ];

  RouteMatrix createMatrix({bool castleUnavailable = false}) {
    return RouteMatrix(
      pointIds: ['hotel', 'castle', 'bridge', 'square'],
      profile: 'foot-walking',
      distances: [
        [0, castleUnavailable ? null : 1500, 500, 700],
        [
          castleUnavailable ? null : 1500,
          0,
          castleUnavailable ? null : 1000,
          castleUnavailable ? null : 1200,
        ],
        [500, castleUnavailable ? null : 1000, 0, 400],
        [700, castleUnavailable ? null : 1200, 400, 0],
      ],
      durations: [
        [0, castleUnavailable ? null : 1200, 360, 480],
        [
          castleUnavailable ? null : 1200,
          0,
          castleUnavailable ? null : 720,
          castleUnavailable ? null : 900,
        ],
        [360, castleUnavailable ? null : 720, 0, 300],
        [480, castleUnavailable ? null : 900, 300, 0],
      ],
    );
  }

  DayPlanResult optimize(
    int availableMinutes, {
    bool castleUnavailable = false,
  }) {
    return DayPlanOptimizer.optimize(
      attractions: attractions,
      points: points,
      matrix: createMatrix(castleUnavailable: castleUnavailable),
      availableMinutes: availableMinutes,
      start: hotel,
      returnToStart: true,
    );
  }

  test('Plan miesci sie w dostepnym czasie', () {
    final result = optimize(180);

    expect(result.isFeasible, isTrue);
    expect(result.totalMinutes, lessThanOrEqualTo(180));
  });

  test('Wszystkie atrakcje mieszcza sie w 300 minutach', () {
    final result = optimize(300);

    expect(result.selectedAttractions.length, 3);
    expect(result.totalScore, 270);
    expect(result.visitMinutes, 210);
    expect(result.isFeasible, isTrue);
  });

  test('Czas przemieszczania jest uwzgledniany', () {
    final result = optimize(300);

    expect(result.travelSeconds, greaterThan(0));
    expect(
      result.totalMinutes,
      closeTo(result.visitMinutes + result.travelSeconds / 60, 0.000001),
    );
  });

  test('Algorytm usuwa atrakcje przy przekroczeniu czasu', () {
    final result = optimize(120);

    expect(result.selectedAttractions.length, lessThan(3));
    expect(result.isFeasible, isTrue);
    expect(result.totalScore, 175);
    expect(
      result.selectedAttractions.map((a) => a.id),
      unorderedEquals(['bridge', 'square']),
    );
  });

  test('Trasa A-A wraca do punktu startowego', () {
    final result = optimize(300);

    expect(result.route.first.id, 'hotel');
    expect(result.route.last.id, 'hotel');
  });

  test('Trasa A-B konczy sie w wybranym punkcie', () {
    final result = DayPlanOptimizer.optimize(
      attractions: attractions,
      points: points,
      matrix: createMatrix(),
      availableMinutes: 300,
      start: hotel,
      end: square,
      returnToStart: false,
    );

    expect(result.route.first.id, 'hotel');
    expect(result.route.last.id, 'square');
    expect(result.isFeasible, isTrue);
  });

  test('Atrakcje nie sa odwiedzane wielokrotnie', () {
    final result = optimize(300);

    final ids = result.selectedAttractions.map((a) => a.id).toList();

    expect(ids.length, ids.toSet().length);
  });

  test('Niedostepna atrakcja zostaje pominieta', () {
    final result = optimize(300, castleUnavailable: true);

    expect(
      result.selectedAttractions.map((a) => a.id),
      isNot(contains('castle')),
    );

    expect(result.isFeasible, isTrue);
  });

  test('Brak dostepnego czasu', () {
    final result = optimize(0);

    expect(result.selectedAttractions, isEmpty);
    expect(result.totalMinutes, 0);
    expect(result.totalScore, 0);
    expect(result.isFeasible, isTrue);
  });

  test('Ujemny limit czasu jest niedozwolony', () {
    expect(() => optimize(-10), throwsArgumentError);
  });

  test('Pozostaly czas jest poprawnie obliczany', () {
    final result = optimize(300);

    expect(
      result.remainingMinutes,
      closeTo(300 - result.totalMinutes, 0.000001),
    );
  });

  test('Punkt startowy nie jest naliczany dwukrotnie', () {
    final result = DayPlanOptimizer.optimize(
      attractions: attractions,
      points: points,
      matrix: createMatrix(),
      availableMinutes: 300,
      start: bridge,
      returnToStart: true,
    );

    expect(result.route.first.id, 'bridge');
    expect(result.route.last.id, 'bridge');
    expect(result.visitMinutes, 210);
    expect(result.totalScore, 270);

    expect(result.selectedAttractions.where((a) => a.id == 'bridge').length, 1);
  });

  test('Czas trasy jest zgodny z macierza', () {
    final result = optimize(300);

    final expectedSeconds = createMatrix().totalCost(
      result.route.map((p) => p.id).toList(),
      RouteCriterion.duration,
    );

    expect(result.travelSeconds, closeTo(expectedSeconds, 0.000001));
  });

  test('Brak atrakcji do zwiedzania', () {
    final result = DayPlanOptimizer.optimize(
      attractions: [],
      points: points,
      matrix: createMatrix(),
      availableMinutes: 300,
      start: hotel,
      returnToStart: true,
    );

    expect(result.selectedAttractions, isEmpty);
    expect(result.totalScore, 0);
    expect(result.totalMinutes, 0);
    expect(result.isFeasible, isTrue);
  });

  test('Obowiazkowa atrakcja przekracza limit czasu', () {
    expect(
      () => DayPlanOptimizer.optimize(
        attractions: attractions,
        points: points,
        matrix: createMatrix(),
        availableMinutes: 10,
        start: castle,
        returnToStart: true,
      ),
      throwsStateError,
    );
  });

  test('Odleglosc trasy jest zgodna z macierza', () {
    final result = optimize(300);

    final expectedMeters = createMatrix().totalCost(
      result.route.map((p) => p.id).toList(),
      RouteCriterion.distance,
    );

    expect(result.distanceKm, closeTo(expectedMeters / 1000, 0.000001));
  });
}
