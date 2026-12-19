import 'travel_design.dart';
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

  static const greetingName = 'Aniu';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                Transform.rotate(
                  angle: -0.55,
                  child: const Icon(Icons.send_rounded, color: coral, size: 30),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Travel Planner',
                    style: heading.copyWith(fontSize: 22),
                  ),
                ),
                CircleAvatar(
                  backgroundColor: const Color(0xfffcebe6),
                  foregroundColor: wine,
                  child: Text(greetingName.characters.first),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Cześć, $greetingName!',
              style: heading.copyWith(fontSize: 37),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Text('Moje podróże', style: heading)),
                IconButton(
                  onPressed: refresh,
                  tooltip: 'Odśwież',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<dynamic>>(
              future: trips,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: refresh,
                    child: const Text(
                      'Nie udało się pobrać podróży. Spróbuj ponownie',
                    ),
                  );
                }
                final rows = (snapshot.data ?? [])
                    .cast<Map<String, dynamic>>()
                    .toList();
                final today = DateUtils.dateOnly(DateTime.now());
                bool past(Map<String, dynamic> t) =>
                    DateTime.parse(t['end_date'] as String).isBefore(today);
                rows.sort((a, b) {
                  if (past(a) != past(b)) return past(a) ? 1 : -1;
                  return past(a)
                      ? (b['end_date'] as String).compareTo(
                          a['end_date'] as String,
                        )
                      : (a['start_date'] as String).compareTo(
                          b['start_date'] as String,
                        );
                });
                return Column(
                  children: [
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(22),
                        child: Text('Zaplanuj swój pierwszy wyjazd.'),
                      ),
                    for (final trip in rows)
                      TravelCard(
                        trip: trip,
                        open: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TripDetailsScreen(trip: trip),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: createTrip,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xffb74738),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add, size: 27),
              label: const Text(
                'Nowa podróż',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
