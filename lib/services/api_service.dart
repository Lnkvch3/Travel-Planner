import 'dart:convert';
import 'package:http/http.dart' as http;

class StaleDayPlanException implements Exception {
  const StaleDayPlanException();
}

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8001',
  );
  static http.Client client = http.Client();

  static Future<List<dynamic>> getTrips() async {
    final response = await http.get(Uri.parse('$baseUrl/trips'));
    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    }
    throw Exception('Błąd pobierania podróży');
  }

  static Future<Map<String, dynamic>> createTrip({
    required String title,
    required String destination,
    required String startDate,
    required String endDate,
    String? description,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/trips'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title,
        'destination': destination,
        'start_date': startDate,
        'end_date': endDate,
        'description': description,
      }),
    );
    if (response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }
    throw Exception('Błąd tworzenia podróży');
  }

  static Future<List<dynamic>> getAttractions(int tripId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/trips/$tripId/attractions'),
    );
    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    }
    throw Exception('Błąd pobierania atrakcji: ${response.statusCode}');
  }

  static Future<Map<String, dynamic>> addAttraction({
    required int tripId,
    required String name,
    String? description,
    double? latitude,
    double? longitude,
    String? visitDate,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/trips/$tripId/attractions'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'description': description,
        'latitude': latitude,
        'longitude': longitude,
        'visit_date': visitDate,
      }),
    );
    if (response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }
    throw Exception('Błąd dodawania atrakcji: ${response.statusCode}');
  }

  static Future<void> deleteAttraction({
    required int tripId,
    required int attractionId,
  }) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/trips/$tripId/attractions/$attractionId'),
    );
    if (response.statusCode != 204) {
      throw Exception('Błąd usuwania atrakcji: ${response.statusCode}');
    }
  }
  // =====================================
  // POBIERANIE ZAPISANEGO PLANU DNIA
  // =====================================

  static Future<Map<String, dynamic>?> getDayPlan({
    required int tripId,
    required String planDate,
  }) async {
    final uri = Uri.parse('$baseUrl/trips/$tripId/day-plans/$planDate');

    final response = await client.get(uri).timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }

    if (response.statusCode == 404) {
      return null;
    }
    if (response.statusCode == 409) {
      throw Exception(
        'Zapisany plan jest nieaktualny. '
        'Wygeneruj plan ponownie.',
      );
    }
    if (response.statusCode == 409) {
      throw const StaleDayPlanException();
    }
    throw Exception('Błąd pobierania planu dnia: ${response.statusCode}');
  }
  // =====================================
  // ZAPISYWANIE PLANU DNIA
  // =====================================

  static Future<Map<String, dynamic>> saveDayPlan({
    required int tripId,
    required String planDate,
    required int availableMinutes,
    required List<Map<String, dynamic>> preferences,
    required List<int> selectedAttractionIds,
    bool includeTravelTime = false,
    String? transportProfile,
    bool returnToStart = true,
    int? startAttractionId,
    int? endAttractionId,
    double travelSeconds = 0.0,
    double distanceKm = 0.0,
  }) async {
    final uri = Uri.parse('$baseUrl/trips/$tripId/day-plans/$planDate');

    final response = await client
        .put(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'available_minutes': availableMinutes,
            'preferences': preferences,
            'selected_attraction_ids': selectedAttractionIds,
            'include_travel_time': includeTravelTime,
            'transport_profile': transportProfile,
            'return_to_start': returnToStart,
            'start_attraction_id': startAttractionId,
            'end_attraction_id': endAttractionId,
            'travel_seconds': travelSeconds,
            'distance_km': distanceKm,
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    }

    if (response.statusCode == 422) {
      throw Exception(
        'Niepoprawny plan dnia. Sprawdź dostępny czas '
        'i aktualną listę atrakcji.',
      );
    }

    if (response.statusCode == 409) {
      throw Exception('Plan jest nieaktualny. Wygeneruj go ponownie.');
    }

    throw Exception('Błąd zapisywania planu dnia: ${response.statusCode}');
  }

  static Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    final trimmedQuery = query.trim();

    if (trimmedQuery.length < 3) return [];

    final uri = Uri.parse(
      '$baseUrl/places/search',
    ).replace(queryParameters: {'q': trimmedQuery});

    final response = await http.get(uri).timeout(const Duration(seconds: 45));

    if (response.statusCode == 200) {
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;

      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    }

    if (response.statusCode == 429) {
      throw Exception('Zbyt wiele zapytań. Spróbuj ponownie za chwilę.');
    }

    throw Exception(
      'Nie udało się wyszukać miejsc '
      '(kod ${response.statusCode}).',
    );
  }

  static Future<List<Map<String, dynamic>>> discoverPlaces({
    required double latitude,
    required double longitude,
    required String category,
    int radius = 10000,
  }) async {
    final uri = Uri.parse('$baseUrl/places/discover').replace(
      queryParameters: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'radius': radius.toString(),
        'category': category,
      },
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 110));
    if (response.statusCode != 200) {
      throw Exception(
        'Nie udało się pobrać katalogu (kod ${response.statusCode}).',
      );
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<Map<String, dynamic>> getPlaceDetails(String wikipedia) async {
    final uri = Uri.parse(
      '$baseUrl/places/details',
    ).replace(queryParameters: {'wikipedia': wikipedia});
    final response = await http.get(uri).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception(
        'Nie udało się pobrać opisu (kod ${response.statusCode}).',
      );
    }
    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }

  static Future<Map<String, dynamic>> getOpenTripMapDetails(String xid) async {
    final uri = Uri.parse(
      '$baseUrl/places/opentripmap-details',
    ).replace(queryParameters: {'xid': xid});

    final response = await http.get(uri).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Nie udało się pobrać szczegółów '
        '(kod ${response.statusCode})',
      );
    }

    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }

  static Future<Map<String, dynamic>> getRouteMatrix({
    required List<List<double>> locations,
    String profile = 'foot-walking',
  }) async {
    final uri = Uri.parse('$baseUrl/routes/matrix');

    final response = await client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'locations': locations, 'profile': profile}),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw Exception(
        'Nie udało się pobrać macierzy tras '
        '(kod ${response.statusCode}).',
      );
    }

    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }

  static Future<Map<String, dynamic>> getRouteDirections({
    required List<List<double>> locations,
    String profile = 'foot-walking',
  }) async {
    final uri = Uri.parse('$baseUrl/routes/directions');

    final response = await client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'locations': locations, 'profile': profile}),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw Exception(
        'Nie udało się pobrać przebiegu trasy '
        '(kod ${response.statusCode}).',
      );
    }

    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }

  static Future<dynamic> _expenseRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));

    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final response = await (() async {
      final streamed = await client.send(request);
      return http.Response.fromStream(streamed);
    })().timeout(const Duration(seconds: 30));

    final responseText = utf8.decode(response.bodyBytes);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Błąd serwera: ${response.statusCode}';

      try {
        final data = jsonDecode(responseText);
        if (data is Map && data['detail'] is String) {
          message = data['detail'] as String;
        }
      } catch (_) {}

      throw Exception(message);
    }

    if (responseText.isEmpty) return null;

    return jsonDecode(responseText);
  }

  static Future<List<Map<String, dynamic>>> getExpenseMembers(
    int tripId,
  ) async {
    final data = await _expenseRequest('GET', '/trips/$tripId/participants');

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  static Future<void> addExpenseMember({
    required int tripId,
    required String username,
    required String email,
  }) async {
    await _expenseRequest(
      'POST',
      '/trips/$tripId/participants',
      body: {'username': username, 'email': email},
    );
  }

  static Future<void> deleteExpenseMember({
    required int tripId,
    required int participantId,
  }) async {
    await _expenseRequest(
      'DELETE',
      '/trips/$tripId/participants/$participantId',
    );
  }

  static Future<List<Map<String, dynamic>>> getExpenses(int tripId) async {
    final data = await _expenseRequest('GET', '/trips/$tripId/expenses');

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  static Future<void> createExpense({
    required int tripId,
    required String title,
    required int amountInCents,
    required int paidByParticipantId,
    required List<int> participantIds,
  }) async {
    await _expenseRequest(
      'POST',
      '/trips/$tripId/expenses',
      body: {
        'title': title,
        'amount_in_cents': amountInCents,
        'paid_by_participant_id': paidByParticipantId,
        'participant_ids': participantIds,
      },
    );
  }

  static Future<void> deleteExpense({
    required int tripId,
    required int expenseId,
  }) async {
    await _expenseRequest('DELETE', '/trips/$tripId/expenses/$expenseId');
  }

  static Future<void> updateTrip({
    required int tripId,
    required String title,
    required String destination,
    required String startDate,
    required String endDate,
    String? description,
  }) async {
    await _expenseRequest(
      'PUT',
      '/trips/$tripId',
      body: {
        'title': title,
        'destination': destination,
        'start_date': startDate,
        'end_date': endDate,
        'description': description,
      },
    );
  }

  static Future<void> deleteTrip({required int tripId}) async {
    await _expenseRequest('DELETE', '/trips/$tripId');
  }

  static Future<void> updateAttraction({
    required int tripId,
    required int attractionId,
    required String name,
    required String visitDate,
    String? description,
  }) async {
    await _expenseRequest(
      'PATCH',
      '/trips/$tripId/attractions/$attractionId',
      body: {'name': name, 'description': description, 'visit_date': visitDate},
    );
  }
}
