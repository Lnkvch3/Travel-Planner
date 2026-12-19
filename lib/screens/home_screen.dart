import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'create_trip_screen.dart';
import 'trip_details_screen.dart';

class HomeScreen extends StatefulWidget {
  final bool active;
  const HomeScreen({super.key, this.active = true});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<dynamic>> trips;

  @override
  void initState() {
    super.initState();
    trips = ApiService.getTrips();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) trips = ApiService.getTrips();
  }

  Future<void> refresh() async {
    setState(() => trips = ApiService.getTrips());
    try {
      await trips;
    } catch (_) {
      // FutureBuilder wyświetli błąd.
    }
  }

  Future<void> createTrip() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateTripScreen()),
    );
    if (mounted && created == true) await refresh();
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
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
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
                    'Planuj wspólnie, odkrywaj atrakcje i rozliczaj wydatki bez stresu.',
                    style: TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: createTrip,
              icon: const Icon(Icons.add),
              label: const Text('Utwórz nową podróż'),
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Moje podróże',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: trips,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.error_outline),
                      title: const Text('Nie udało się pobrać podróży'),
                      trailing: IconButton(
                        onPressed: refresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  );
                }
                final rows = snapshot.data ?? [];
                if (rows.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.luggage_outlined),
                      title: Text('Brak podróży'),
                      subtitle: Text('Utwórz swoją pierwszą podróż!'),
                    ),
                  );
                }
                return Column(
                  children: rows.map((item) {
                    final trip = item as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TripDetailsScreen(trip: trip),
                          ),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFCE8F0),
                          child: Icon(
                            Icons.flight_takeoff,
                            color: Color(0xFFB85D85),
                          ),
                        ),
                        title: Text(
                          trip['title'] as String,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${trip['destination']}\n${trip['start_date']} – ${trip['end_date']}',
                        ),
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
