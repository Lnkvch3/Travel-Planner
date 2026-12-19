import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'trip_route_screen.dart';

class ItineraryScreen extends StatefulWidget {
  final bool active;

  const ItineraryScreen({super.key, this.active = true});

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  Future<List<dynamic>>? tripsFuture;

  @override
  void initState() {
    super.initState();

    if (widget.active) {
      tripsFuture = ApiService.getTrips();
    }
  }

  @override
  void didUpdateWidget(covariant ItineraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.active && !oldWidget.active) {
      tripsFuture = ApiService.getTrips();
    }
  }

  void refreshTrips() {
    setState(() {
      tripsFuture = ApiService.getTrips();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan podróży'),
        actions: [
          IconButton(
            tooltip: 'Odśwież',
            onPressed: refreshTrips,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: tripsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Nie udało się pobrać podróży.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: refreshTrips,
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          final trips = snapshot.data ?? [];

          if (trips.isEmpty) {
            return const Center(
              child: Text('Utwórz podróż, aby zaplanować zwiedzanie.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Zaplanuj zwiedzanie',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              const Text(
                'Wybierz podróż, aby zarządzać atrakcjami '
                'i planować trasy na poszczególne dni.',
              ),

              const SizedBox(height: 20),

              ...trips.map((item) {
                final trip = Map<String, dynamic>.from(item as Map);

                final title = trip['title']?.toString() ?? 'Podróż';

                final destination = trip['destination']?.toString() ?? '';

                final startDate = trip['start_date']?.toString() ?? '';

                final endDate = trip['end_date']?.toString() ?? '';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),

                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFCE8F0),
                      child: Icon(
                        Icons.route_outlined,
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

                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => TripRouteScreen(trip: trip),
                        ),
                      );
                    },
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
