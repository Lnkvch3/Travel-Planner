import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'create_trip_screen.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late Future<List<dynamic>> _tripsFuture;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  void _loadTrips() {
    _tripsFuture = ApiService.getTrips();
  }

  Future<void> _refresh() async {
    setState(_loadTrips);

    try {
      await _tripsFuture;
    } catch (_) {}
  }

  Future<void> _addTrip() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateTripScreen()),
    );

    if (!mounted) return;

    if (created == true) {
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Moje podróże')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<dynamic>>(
          future: _tripsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return ListView(
                children: const [
                  ListTile(
                    title: Text('Nie udało się pobrać podróży'),
                    subtitle: Text('Sprawdź backend FastAPI.'),
                  ),
                ],
              );
            }

            final trips = snapshot.data ?? [];

            if (trips.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 80),
                  Icon(Icons.luggage_outlined, size: 60),
                  SizedBox(height: 12),
                  Center(child: Text('Brak zapisanych podróży')),
                ],
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: trips.length,
              itemBuilder: (context, index) {
                final trip = trips[index] as Map<String, dynamic>;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(
                      Icons.flight_takeoff,
                      color: Color(0xFFB85D85),
                    ),
                    title: Text(trip['title']?.toString() ?? 'Podróż'),
                    subtitle: Text(
                      '${trip['destination'] ?? ''}\n'
                      '${trip['start_date'] ?? ''} – '
                      '${trip['end_date'] ?? ''}',
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTrip,
        icon: const Icon(Icons.add),
        label: const Text('Nowa podróż'),
      ),
    );
  }
}
