import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../algorithms/route_optimizer.dart';
import 'add_attraction_screen.dart';
import 'day_route_screen.dart';
import 'day_planner_screen.dart';

class TripRouteScreen extends StatefulWidget {
  final Map<String, dynamic> trip;

  const TripRouteScreen({super.key, required this.trip});

  @override
  State<TripRouteScreen> createState() => _TripRouteScreenState();
}

class _TripRouteScreenState extends State<TripRouteScreen> {
  List<dynamic> attractions = [];
  bool isLoading = true;
  String? errorMessage;

  int get tripId => (widget.trip['id'] as num).toInt();

  @override
  void initState() {
    super.initState();
    loadAttractions();
  }

  // POBIERANIE ATRAKCJI Z POSTGRESQL
  Future<void> loadAttractions() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final result = await ApiService.getAttractions(tripId);

      if (!mounted) return;

      setState(() {
        attractions = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'Nie udało się pobrać atrakcji: $e';
        isLoading = false;
      });
    }
  }

  // DNI PODRÓŻY
  List<DateTime> get tripDays {
    final start = DateTime.parse(widget.trip['start_date'].toString());

    final end = DateTime.parse(widget.trip['end_date'].toString());

    final days = <DateTime>[];

    for (
      var day = start;
      !day.isAfter(end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      days.add(day);
    }

    return days;
  }

  // FORMAT DATY DO WYŚWIETLANIA
  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year}';
  }

  // FORMAT DATY DO API
  String apiDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // OTWIERANIE FORMULARZA DODAWANIA ATRAKCJI
  Future<void> openAddAttraction(DateTime day) async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AddAttractionScreen(tripId: tripId, visitDate: day),
      ),
    );

    if (!mounted) return;

    if (added == true) {
      await loadAttractions();
    }
  }

  // USUWANIE ATRAKCJI
  Future<void> deleteAttraction(int attractionId) async {
    try {
      await ApiService.deleteAttraction(
        tripId: tripId,
        attractionId: attractionId,
      );

      if (!mounted) return;

      await loadAttractions();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Atrakcja została usunięta')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nie udało się usunąć atrakcji: $e')),
      );
    }
  }

  // POTWIERDZENIE USUNIĘCIA ATRAKCJI
  Future<void> confirmDeleteAttraction(
    int attractionId,
    String attractionName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Usuń atrakcję'),
        content: Text(
          'Czy na pewno chcesz usunąć atrakcję "$attractionName"? Zapisany plan tego dnia również zostanie usunięty.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Usuń'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (confirmed == true) {
      await deleteAttraction(attractionId);
    }
  }

  // OTWIERANIE EKRANU OPTYMALIZACJI TRASY
  Future<void> openRouteOptimization(
    DateTime day,
    List<dynamic> dayAttractions,
  ) async {
    final routePoints = <RoutePoint>[];

    for (final attraction in dayAttractions) {
      final latitude = attraction['latitude'];
      final longitude = attraction['longitude'];

      // Pomijamy atrakcje bez współrzędnych GPS.
      if (latitude == null || longitude == null) {
        continue;
      }

      // PostgreSQL może zwracać współrzędne jako
      // liczby lub tekst, dlatego obsługujemy oba formaty.
      final lat = double.tryParse(latitude.toString());
      final lon = double.tryParse(longitude.toString());

      if (lat == null || lon == null) {
        continue;
      }

      routePoints.add(
        RoutePoint(
          id: attraction['id'].toString(),
          name: attraction['name'].toString(),
          latitude: lat,
          longitude: lon,
        ),
      );
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            DayRouteScreen(date: formatDate(day), attractions: routePoints),
      ),
    );
  }

  Future<void> openDayPlanner(
    DateTime day,
    List<dynamic> dayAttractions,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DayPlannerScreen(
          tripId: tripId,
          planDate: apiDate(day),
          date: formatDate(day),
          attractions: dayAttractions,
        ),
      ),
    );

    if (mounted) {
      await loadAttractions();
    }
  }

  Future<void> editAttraction(Map<String, dynamic> item) async {
    var name = item['name'] as String;
    var description = item['description'] as String? ?? '';
    var date = item['visit_date'] as String;
    final days = tripDays;
    final form = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edytuj atrakcję'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Nazwa atrakcji'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Podaj nazwę' : null,
                onChanged: (v) => name = v,
              ),
              TextFormField(
                initialValue: description,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Opis'),
                onChanged: (v) => description = v,
              ),
              DropdownButtonFormField<String>(
                initialValue: date,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Dzień zwiedzania',
                ),
                items: [
                  for (final day in days)
                    DropdownMenuItem(
                      value: apiDate(day),
                      child: Text(formatDate(day)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) date = value;
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Zmiana usunie zapisany plan tego dnia. Przeniesienie atrakcji usunie plany obu dni. Pozostałe atrakcje zostaną zachowane.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Zapisz zmiany'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    if (name.trim() == item['name'] &&
        description.trim() == (item['description'] ?? '') &&
        date == item['visit_date']) {
      return;
    }
    setState(() => isLoading = true);
    try {
      await ApiService.updateAttraction(
        tripId: tripId,
        attractionId: item['id'] as int,
        name: name.trim(),
        description: description.trim(),
        visitDate: date,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Zapisano zmiany atrakcji')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Nie potwierdzono zapisu. $e')));
    }
    if (mounted) await loadAttractions();
  }

  // KARTA JEDNEGO DNIA PODRÓŻY
  Widget buildDayCard(DateTime day) {
    final date = apiDate(day);

    final dayAttractions = attractions.where((attraction) {
      return attraction['visit_date'] == date;
    }).toList();

    final attractionsWithGps = dayAttractions.where((attraction) {
      final lat = double.tryParse(attraction['latitude']?.toString() ?? '');
      final lon = double.tryParse(attraction['longitude']?.toString() ?? '');
      return lat != null && lon != null;
    }).length;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // DATA
            Text(
              formatDate(day),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            // INFORMACJA O BRAKU ATRAKCJI
            if (dayAttractions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Brak atrakcji na ten dzień',
                  style: TextStyle(color: Colors.grey),
                ),
              ),

            // LISTA ATRAKCJI
            ...dayAttractions.map((attraction) {
              final attractionId = (attraction['id'] as num).toInt();

              final attractionName = attraction['name'].toString();

              final description = attraction['description']?.toString();

              final hasGps =
                  attraction['latitude'] != null &&
                  attraction['longitude'] != null;

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  hasGps ? Icons.place : Icons.place_outlined,
                  color: const Color(0xFFB85D85),
                ),
                title: Text(attractionName),
                subtitle: description != null && description.isNotEmpty
                    ? Text(description)
                    : null,
                trailing: PopupMenuButton<String>(
                  tooltip: 'Opcje atrakcji',
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edytuj lub przenieś'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Usuń atrakcję'),
                    ),
                  ],
                  onSelected: (action) {
                    if (action == 'edit') {
                      editAttraction(attraction as Map<String, dynamic>);
                    } else {
                      confirmDeleteAttraction(attractionId, attractionName);
                    }
                  },
                ),
              );
            }),

            const SizedBox(height: 8),

            // DODAWANIE ATRAKCJI
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  openAddAttraction(day);
                },
                icon: const Icon(Icons.add),
                label: const Text('Dodaj atrakcję'),
              ),
            ),

            const SizedBox(height: 8),
            // DOBÓR ATRAKCJI DO DOSTĘPNEGO CZASU
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: dayAttractions.isNotEmpty
                    ? () {
                        openDayPlanner(day, dayAttractions);
                      }
                    : null,
                icon: const Icon(Icons.calendar_month),
                label: const Text('Dobierz atrakcje do czasu'),
              ),
            ),

            const SizedBox(height: 8),
            // OPTYMALIZACJA TRASY
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: attractionsWithGps >= 2
                    ? () {
                        openRouteOptimization(day, dayAttractions);
                      }
                    : null,
                icon: const Icon(Icons.route),
                label: const Text('Optymalizuj trasę'),
              ),
            ),

            if (attractionsWithGps < 2)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Do optymalizacji potrzebne są co najmniej '
                  '2 atrakcje ze współrzędnymi GPS '
                  '($attractionsWithGps/2).',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tripTitle = widget.trip['title']?.toString() ?? 'Podróż';

    return Scaffold(
      appBar: AppBar(title: const Text('Plan dni')),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: loadAttractions,
                      child: const Text('Spróbuj ponownie'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: loadAttractions,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    tripTitle,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text('Zaplanuj atrakcje na każdy dzień podróży.'),

                  const SizedBox(height: 24),

                  ...tripDays.map(buildDayCard),
                ],
              ),
            ),
    );
  }
}
