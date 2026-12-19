import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'trip_expenses_screen.dart';

class ExpensesScreen extends StatefulWidget {
  final bool active;

  const ExpensesScreen({super.key, this.active = true});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  Future<List<dynamic>>? tripsFuture;

  @override
  void initState() {
    super.initState();

    if (widget.active) {
      tripsFuture = ApiService.getTrips();
    }
  }

  @override
  void didUpdateWidget(covariant ExpensesScreen oldWidget) {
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
        title: const Text('Wydatki i rozliczenia'),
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
              child: Text('Nie masz jeszcze żadnych podróży.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Wybierz podróż',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ...trips.map((item) {
                final trip = Map<String, dynamic>.from(item as Map);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 32,
                      color: Color(0xFFB85D85),
                    ),
                    title: Text(
                      trip['title']?.toString() ?? 'Podróż',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(trip['destination']?.toString() ?? ''),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => TripExpensesScreen(trip: trip),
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
