import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:travel_planner/services/api_service.dart';

void main() {
  late http.Client originalClient;

  final savedPlan = {
    'id': 1,
    'trip_id': 1,
    'plan_date': '2026-12-12',
    'available_minutes': 180,
    'preferences': [
      {'attraction_id': 1, 'duration_minutes': 60, 'priority': 5},
    ],
    'selected_attraction_ids': [1],
    'total_minutes': 60,
    'total_score': 5,
  };

  setUp(() {
    originalClient = ApiService.client;
  });

  tearDown(() {
    ApiService.client.close();
    ApiService.client = originalClient;
  });

  test('GET pobiera zapisany plan dnia', () async {
    ApiService.client = MockClient((request) async {
      expect(request.method, 'GET');

      expect(request.url.path, '/trips/1/day-plans/2026-12-12');

      return http.Response(jsonEncode(savedPlan), 200);
    });

    final result = await ApiService.getDayPlan(
      tripId: 1,
      planDate: '2026-12-12',
    );

    expect(result, isNotNull);
    expect(result!['available_minutes'], 180);
    expect(result['total_minutes'], 60);
    expect(result['total_score'], 5);
    expect(result['selected_attraction_ids'], [1]);
  });

  test('GET zwraca null, gdy plan nie istnieje', () async {
    ApiService.client = MockClient((request) async {
      return http.Response('{"detail":"Nie zapisano jeszcze planu"}', 404);
    });

    final result = await ApiService.getDayPlan(
      tripId: 1,
      planDate: '2026-12-12',
    );

    expect(result, isNull);
  });

  test('GET obsluguje blad serwera', () async {
    ApiService.client = MockClient((request) async {
      return http.Response('Server error', 500);
    });

    await expectLater(
      ApiService.getDayPlan(tripId: 1, planDate: '2026-12-12'),
      throwsException,
    );
  });

  test('PUT poprawnie wysyla i zapisuje plan', () async {
    ApiService.client = MockClient((request) async {
      expect(request.method, 'PUT');

      expect(request.url.path, '/trips/1/day-plans/2026-12-12');

      final body = jsonDecode(request.body);

      expect(body['available_minutes'], 180);
      expect(body['selected_attraction_ids'], [1]);
      expect(body['preferences'][0]['priority'], 5);
      expect(body['preferences'][0]['duration_minutes'], 60);

      return http.Response(jsonEncode(savedPlan), 200);
    });

    final result = await ApiService.saveDayPlan(
      tripId: 1,
      planDate: '2026-12-12',
      availableMinutes: 180,
      preferences: [
        {'attraction_id': 1, 'duration_minutes': 60, 'priority': 5},
      ],
      selectedAttractionIds: [1],
    );

    expect(result['id'], 1);
    expect(result['total_minutes'], 60);
  });

  test('PUT obsluguje odrzucenie niepoprawnego planu', () async {
    ApiService.client = MockClient((request) async {
      return http.Response('{"detail":"Plan przekracza dostepny czas"}', 422);
    });

    await expectLater(
      ApiService.saveDayPlan(
        tripId: 1,
        planDate: '2026-12-12',
        availableMinutes: 60,
        preferences: [
          {'attraction_id': 1, 'duration_minutes': 120, 'priority': 5},
        ],
        selectedAttractionIds: [1],
      ),
      throwsException,
    );
  });

  test('PUT obsluguje blad serwera', () async {
    ApiService.client = MockClient((request) async {
      return http.Response('Server error', 500);
    });

    await expectLater(
      ApiService.saveDayPlan(
        tripId: 1,
        planDate: '2026-12-12',
        availableMinutes: 180,
        preferences: [],
        selectedAttractionIds: [],
      ),
      throwsException,
    );
  });
}
