import 'package:flutter_test/flutter_test.dart';
import 'package:travel_planner/algorithms/knapsack.dart';

void main() {
  const attractions = [
    AttractionOption(
      id: 'castle',
      name: 'Zamek',
      durationMinutes: 120,
      score: 95,
    ),
    AttractionOption(
      id: 'museum',
      name: 'Muzeum',
      durationMinutes: 90,
      score: 80,
    ),
    AttractionOption(
      id: 'bridge',
      name: 'Most Karola',
      durationMinutes: 30,
      score: 85,
    ),
    AttractionOption(
      id: 'square',
      name: 'Rynek',
      durationMinutes: 60,
      score: 90,
    ),
  ];

  test('Algorytm wybiera optymalny zestaw', () {
    final result = Knapsack.optimize(
      attractions: attractions,
      availableMinutes: 120,
    );

    expect(result.totalScore, 175);
    expect(result.totalMinutes, 90);

    expect(
      result.selectedAttractions.map((a) => a.id),
      unorderedEquals(['bridge', 'square']),
    );
  });

  test('Czas zwiedzania nie przekracza limitu', () {
    final result = Knapsack.optimize(
      attractions: attractions,
      availableMinutes: 180,
    );

    expect(result.totalMinutes, lessThanOrEqualTo(180));
  });

  test('Wszystkie atrakcje mieszcza sie w czasie', () {
    final result = Knapsack.optimize(
      attractions: attractions,
      availableMinutes: 300,
    );

    expect(result.selectedAttractions.length, 4);
    expect(result.totalMinutes, 300);
    expect(result.totalScore, 350);
  });

  test('Brak dostepnego czasu', () {
    final result = Knapsack.optimize(
      attractions: attractions,
      availableMinutes: 0,
    );

    expect(result.selectedAttractions, isEmpty);
    expect(result.totalScore, 0);
    expect(result.totalMinutes, 0);
  });

  test('Brak atrakcji', () {
    final result = Knapsack.optimize(attractions: [], availableMinutes: 120);

    expect(result.selectedAttractions, isEmpty);
    expect(result.totalScore, 0);
  });

  test('Ujemny limit czasu jest niedozwolony', () {
    expect(
      () => Knapsack.optimize(attractions: attractions, availableMinutes: -10),
      throwsArgumentError,
    );
  });

  test('Atrakcja nie moze zostac wybrana wielokrotnie', () {
    final result = Knapsack.optimize(
      attractions: [attractions.first],
      availableMinutes: 500,
    );

    expect(result.selectedAttractions.length, 1);
    expect(result.totalScore, 95);
  });

  test('Algorytm odrzuca niepoprawny czas atrakcji', () {
    expect(
      () => Knapsack.optimize(
        attractions: [
          const AttractionOption(
            id: 'invalid',
            name: 'Niepoprawna atrakcja',
            durationMinutes: -30,
            score: 50,
          ),
        ],
        availableMinutes: 120,
      ),
      throwsArgumentError,
    );
  });
}
