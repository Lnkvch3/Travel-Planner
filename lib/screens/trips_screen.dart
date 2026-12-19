import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'create_trip_screen.dart';
import 'trip_details_screen.dart';

enum _Action { edit, delete }

class TripsScreen extends StatefulWidget {
  final bool active;
  const TripsScreen({super.key, this.active = true});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  Future<List<dynamic>>? trips;
  bool deleting = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) trips = ApiService.getTrips();
  }

  @override
  void didUpdateWidget(covariant TripsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) trips = ApiService.getTrips();
  }

  Future<void> refresh() async {
    final request = ApiService.getTrips();
    setState(() => trips = request);
    try {
      await request;
    } catch (_) {
      // FutureBuilder wyświetli błąd.
    }
  }

  Future<void> edit([Map<String, dynamic>? trip]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CreateTripScreen(trip: trip)),
    );
    if (mounted && changed == true) await refresh();
  }

  Future<void> remove(Map<String, dynamic> trip) async {
    if (deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usunąć podróż?'),
        content: Text(
          'Podróż „${trip['title']}” zostanie trwale usunięta razem z atrakcjami, planami dni, wydatkami i listą uczestników. Tej operacji nie można cofnąć.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Usuń podróż'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => deleting = true);
    try {
      await ApiService.deleteTrip(tripId: trip['id'] as int);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Usunięto podróż')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Nie potwierdzono usunięcia. $e')));
    } finally {
      if (mounted) {
        setState(() => deleting = false);
        await refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Moje podróże')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: deleting ? null : () => edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nowa podróż'),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: trips,
        builder: (context, snapshot) {
          if (deleting || snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Nie udało się pobrać podróży'),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }
          final rows = snapshot.data ?? [];
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 104),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (rows.isEmpty)
                  const Center(child: Text('Brak zapisanych podróży')),
                for (final item in rows) tripCard(item as Map<String, dynamic>),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget tripCard(Map<String, dynamic> trip) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TripDetailsScreen(trip: trip)),
        ),
        leading: const Icon(Icons.flight_takeoff, color: Color(0xFFB85D85)),
        title: Text(trip['title'] as String),
        subtitle: Text(
          '${trip['destination']}\n${trip['start_date']} – ${trip['end_date']}',
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<_Action>(
          tooltip: 'Opcje podróży',
          onSelected: (action) {
            if (action == _Action.edit) {
              edit(trip);
            } else {
              remove(trip);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: _Action.edit, child: Text('Edytuj podróż')),
            PopupMenuItem(value: _Action.delete, child: Text('Usuń podróż')),
          ],
        ),
      ),
    );
  }
}
