import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:travel_planner/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:travel_planner/screens/day_planner_screen.dart';

void main() {
  const attractions = [
    {'id': 1, 'name': 'Zamek', 'latitude': 50.0911, 'longitude': 14.4016},
    {'id': 2, 'name': 'Most Karola', 'latitude': 50.0865, 'longitude': 14.4114},
    {'id': 3, 'name': 'Muzeum', 'latitude': 50.0794, 'longitude': 14.4300},
  ];

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DayPlannerScreen(date: '12.12.2026', attractions: attractions),
      ),
    );

    await tester.pumpAndSettle();
  }

  testWidgets('Ekran planowania otwiera sie poprawnie', (tester) async {
    await openScreen(tester);

    expect(find.text('Zaplanuj zwiedzanie'), findsOneWidget);

    expect(find.text('12.12.2026'), findsOneWidget);
    expect(find.text('Dostępny czas zwiedzania'), findsOneWidget);
  });

  testWidgets('Domyslny czas zwiedzania wynosi 6 godzin', (tester) async {
    await openScreen(tester);

    expect(find.text('6 godz. 0 min'), findsOneWidget);
  });

  testWidgets('Uzytkownik moze zmienic dostepny czas', (tester) async {
    await openScreen(tester);

    final slider = find.byType(Slider).first;

    tester.widget<Slider>(slider).onChanged!(3);
    await tester.pumpAndSettle();

    expect(find.text('3 godz. 0 min'), findsOneWidget);
  });

  testWidgets('Knapsack generuje plan zwiedzania', (tester) async {
    await openScreen(tester);

    final button = find.text('Wygeneruj plan zwiedzania');

    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(button);
    await tester.pumpAndSettle();

    final result = find.text('Proponowany plan zwiedzania');

    await tester.scrollUntilVisible(
      result,
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(result, findsOneWidget);
    expect(find.text('Wybrane atrakcje: 3/3'), findsOneWidget);
    expect(find.text('Czas zwiedzania: 3 godz. 0 min'), findsOneWidget);
  });

  testWidgets('Knapsack respektuje ograniczenie czasowe', (tester) async {
    await openScreen(tester);

    final slider = find.byType(Slider).first;

    tester.widget<Slider>(slider).onChanged!(1);
    await tester.pumpAndSettle();

    final button = find.text('Wygeneruj plan zwiedzania');

    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(button);
    await tester.pumpAndSettle();

    final result = find.text('Proponowany plan zwiedzania');

    await tester.scrollUntilVisible(
      result,
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Wybrane atrakcje: 1/3'), findsOneWidget);
    expect(find.text('Czas zwiedzania: 1 godz. 0 min'), findsOneWidget);
  });
  testWidgets('Ekran automatycznie odtwarza zapisany plan', (tester) async {
    final originalClient = ApiService.client;

    final mockClient = MockClient((request) async {
      expect(request.method, 'GET');

      expect(request.url.path, '/trips/1/day-plans/2026-12-12');

      return http.Response(
        jsonEncode({
          'id': 1,
          'trip_id': 1,
          'plan_date': '2026-12-12',
          'available_minutes': 180,
          'preferences': [
            {'attraction_id': 1, 'duration_minutes': 120, 'priority': 5},
          ],
          'selected_attraction_ids': [1],
          'total_minutes': 120,
          'total_score': 5,
        }),
        200,
      );
    });

    ApiService.client = mockClient;

    addTearDown(() {
      mockClient.close();
      ApiService.client = originalClient;
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: DayPlannerScreen(
          tripId: 1,
          planDate: '2026-12-12',
          date: '12.12.2026',
          attractions: [
            {
              'id': 1,
              'name': 'Zamek Praski',
              'latitude': 50.0911,
              'longitude': 14.4016,
            },
          ],
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('3 godz. 0 min'), findsOneWidget);

    expect(find.text('Czas zwiedzania: 120 min'), findsOneWidget);

    final result = find.text('Proponowany plan zwiedzania');

    await tester.scrollUntilVisible(
      result,
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(result, findsOneWidget);

    expect(find.text('Wybrane atrakcje: 1/1'), findsOneWidget);

    expect(find.text('Czas zwiedzania: 2 godz. 0 min'), findsOneWidget);

    expect(find.text('Łączna punktacja: 5'), findsOneWidget);
  });
}
