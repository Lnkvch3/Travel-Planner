import 'package:flutter/material.dart';
import 'trip_expenses_screen.dart';
import 'trip_route_screen.dart';

class TripDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> trip;

  const TripDetailsScreen({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final title = trip['title']?.toString() ?? 'Moja podróż';
    final destination = trip['destination']?.toString() ?? '';
    final startDate = trip['start_date']?.toString() ?? '';
    final endDate = trip['end_date']?.toString() ?? '';
    final description = trip['description']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Szczegóły podróży')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // INFORMACJE O PODRÓŻY
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE8F0),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.flight_takeoff,
                  size: 36,
                  color: Color(0xFFB85D85),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(destination)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text('$startDate – $endDate')),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(description),
                ],
              ],
            ),
          ),

          const SizedBox(height: 28),

          const Text(
            'Organizacja wyjazdu',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 16),

          // SEKCJE PODRÓŻY
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.05,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _sectionCard(
                context,
                icon: Icons.calendar_month_outlined,
                title: 'Plan dni',
                subtitle: 'Atrakcje i trasy',
              ),
              _sectionCard(
                context,
                icon: Icons.people_outline,
                title: 'Uczestnicy',
                subtitle: 'Osoby na wyjeździe',
              ),
              _sectionCard(
                context,
                icon: Icons.receipt_long_outlined,
                title: 'Wydatki',
                subtitle: 'Koszty podróży',
              ),
              _sectionCard(
                context,
                icon: Icons.swap_horiz,
                title: 'Rozliczenia',
                subtitle: 'Kto komu ile zwraca',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),

      onTap: () {
        if (title == 'Plan dni') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TripRouteScreen(trip: trip),
            ),
          );
        } else if (title == 'Wydatki' || title == 'Rozliczenia') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TripExpensesScreen(trip: trip),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Sekcja "$title" będzie dostępna wkrótce.')),
          );
        }
      },

      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: const Color(0xFFB85D85)),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
