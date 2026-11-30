import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'create_trip_screen.dart';
import 'trip_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<dynamic>> _tripsFuture;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  void _loadTrips() {
    _tripsFuture = ApiService.getTrips();
  }

  Future<void> _refreshTrips() async {
    setState(() {
      _loadTrips();
    });

    try {
      await _tripsFuture;
    } catch (_) {
      // FutureBuilder wyświetli błąd połączenia.
    }
  }

  Future<void> _createTrip() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const CreateTripScreen()),
    );

    if (!mounted) return;

    if (created == true) {
      await _refreshTrips();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Travel Planner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshTrips,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),

            // BANER POWITALNY
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFFCE8F0),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.travel_explore,
                    size: 40,
                    color: Color(0xFFB85D85),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Zorganizuj wyjazd.\nCiesz się podróżą.',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Planuj wspólnie, odkrywaj atrakcje '
                    'i rozliczaj wydatki bez stresu.',
                    style: TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // TWORZENIE PODRÓŻY
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _createTrip,
                icon: const Icon(Icons.add),
                label: const Text('Utwórz nową podróż'),
              ),
            ),

            const SizedBox(height: 32),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Moje podróże',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: _refreshTrips,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // PODRÓŻE Z BAZY DANYCH
            FutureBuilder<List<dynamic>>(
              future: _tripsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.error_outline),
                      title: const Text('Nie udało się pobrać podróży'),
                      subtitle: const Text(
                        'Sprawdź, czy FastAPI jest uruchomione.',
                      ),
                      trailing: IconButton(
                        onPressed: _refreshTrips,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  );
                }

                final trips = snapshot.data ?? [];

                if (trips.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.luggage_outlined),
                      title: Text('Brak podróży'),
                      subtitle: Text('Utwórz swoją pierwszą podróż!'),
                    ),
                  );
                }

                return Column(
                  children: trips.map((item) {
                    final trip = item as Map<String, dynamic>;

                    final title = trip['title']?.toString() ?? 'Podróż';

                    final destination = trip['destination']?.toString() ?? '';

                    final startDate = trip['start_date']?.toString() ?? '';

                    final endDate = trip['end_date']?.toString() ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  TripDetailsScreen(trip: trip),
                            ),
                          );
                        },
                        contentPadding: const EdgeInsets.all(14),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFCE8F0),
                          child: Icon(
                            Icons.flight_takeoff,
                            color: Color(0xFFB85D85),
                          ),
                        ),
                        title: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('$destination\n$startDate – $endDate'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
