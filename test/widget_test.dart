import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:travel_planner/main.dart';

void main() {
  testWidgets('Aplikacja uruchamia sie poprawnie', (tester) async {
    await tester.pumpWidget(const TravelPlannerApp());

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(MainNavigation), findsOneWidget);
    expect(find.text('Travel Planner'), findsOneWidget);
  });

  testWidgets('Ekran glowny zawiera najwazniejsze elementy', (tester) async {
    await tester.pumpWidget(const TravelPlannerApp());

    expect(find.text('Zorganizuj wyjazd.\nCiesz się podróżą.'), findsOneWidget);

    expect(find.text('Utwórz nową podróż'), findsOneWidget);

    expect(find.text('Moje podróże'), findsOneWidget);
  });

  testWidgets('Dolna nawigacja zawiera cztery zakladki', (tester) async {
    await tester.pumpWidget(const TravelPlannerApp());

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));

    expect(find.text('Główna'), findsOneWidget);
    expect(find.text('Podróże'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Wydatki'), findsOneWidget);
  });

  testWidgets('Nawigacja pozwala zmieniac zakladki', (tester) async {
    await tester.pumpWidget(const TravelPlannerApp());

    final navigationFinder = find.byType(NavigationBar);

    expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 0);

    await tester.tap(find.text('Podróże'));
    await tester.pump();

    expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 1);

    await tester.tap(find.text('Plan'));
    await tester.pump();

    expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 2);

    await tester.tap(find.text('Wydatki'));
    await tester.pump();

    expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 3);

    await tester.tap(find.text('Główna'));
    await tester.pump();

    expect(tester.widget<NavigationBar>(navigationFinder).selectedIndex, 0);
  });
}
