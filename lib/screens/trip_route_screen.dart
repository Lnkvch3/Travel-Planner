import 'travel_design.dart';
import 'daily_map.dart';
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
        saved = readPlan();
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

  int index = 0;
  late Future<Map<String, dynamic>?> saved;

  Future<Map<String, dynamic>?> readPlan() {
    final future = ApiService.getDayPlan(
      tripId: tripId,
      planDate: apiDate(tripDays[index]),
    );
    future.ignore();
    return future;
  }

  void select(int i) {
    setState(() {
      index = i;
      saved = readPlan();
    });
  }

  Future<void> calendar() async {
    final days = tripDays;
    final result = await showDatePicker(
      context: context,
      initialDate: days[index],
      firstDate: days.first,
      lastDate: days.last,
      helpText: 'Wybierz dzień podróży',
    );
    if (!mounted || result == null) return;
    final i = days.indexWhere((d) => DateUtils.isSameDay(d, result));
    if (i >= 0) select(i);
  }

  Widget stop(dynamic item, bool last) {
    final name = item['name'].toString();
    final description = item['description']?.toString() ?? '';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 7),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: coral, width: 2),
                  ),
                ),
                if (!last)
                  const Expanded(
                    child: VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: Color(0xffdac7c1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 17),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    "${item['duration_minutes'] ?? 60} min",
                    style: const TextStyle(
                      color: Color(0x99000000),
                      fontSize: 16,
                    ),
                  ),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opcje atrakcji',
            onSelected: (value) {
              if (value == 'edit') {
                editAttraction(item as Map<String, dynamic>);
              } else {
                confirmDeleteAttraction(item['id'] as int, name);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edytuj lub przenieś')),
              PopupMenuItem(value: 'delete', child: Text('Usuń atrakcję')),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = tripDays;
    final day = days[index];
    final date = apiDate(day);
    final rows = attractions.where((e) => e['visit_date'] == date).toList();
    final gps = rows.where((e) => pointOf(e) != null).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.trip['title'].toString(),
          style: const TextStyle(fontSize: 17, color: Color(0x99000000)),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
              child: TextButton(
                onPressed: loadAttractions,
                child: Text('$errorMessage • Ponów'),
              ),
            )
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: loadAttractions,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
                  children: [
                    Text(
                      'Plan dnia',
                      style: heading.copyWith(
                        fontSize: 36,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Poprzedni dzień',
                          onPressed: index > 0 ? () => select(index - 1) : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: calendar,
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                            ),
                            label: Text(
                              travelDates({
                                'start_date': date,
                                'end_date': date,
                              }),
                              style: const TextStyle(fontSize: 17, color: wine),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Następny dzień',
                          onPressed: index + 1 < days.length
                              ? () => select(index + 1)
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const Divider(height: 32),
                    FutureBuilder<Map<String, dynamic>?>(
                      key: ValueKey(date),
                      future: saved,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const LinearProgressIndicator();
                        }
                        final plan = snapshot.data;
                        final ids =
                            (plan?['selected_attraction_ids'] as List?) ?? [];
                        final byId = {for (final r in rows) r['id']: r};
                        final valid =
                            plan != null && ids.every(byId.containsKey);
                        final ordered = valid
                            ? ids.map((id) => byId[id]).toList()
                            : rows;
                        final rest = valid
                            ? rows.where((e) => !ids.contains(e['id'])).toList()
                            : [];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (snapshot.hasError || (plan != null && !valid))
                              TextButton(
                                onPressed: () => select(index),
                                child: const Text(
                                  'Plan niedostępny. Wyświetlam wszystkie miejsca. Ponów',
                                ),
                              ),
                            if (valid)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 16),
                                child: Text('Zapisany plan'),
                              ),
                            if (rows.isEmpty)
                              const Text(
                                'Dodaj pierwsze miejsce na ten dzień.',
                              ),
                            for (int i = 0; i < ordered.length; i++)
                              stop(ordered[i], i == ordered.length - 1),
                            if (rest.isNotEmpty)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 16),
                                child: Text(
                                  'Poza planem',
                                  style: TextStyle(color: Color(0x99000000)),
                                ),
                              ),
                            for (int i = 0; i < rest.length; i++)
                              stop(rest[i], i == rest.length - 1),
                            if (ordered.any((e) => pointOf(e) != null))
                              OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DailyMap(
                                      rows: ordered,
                                      plan: valid ? plan : null,
                                      title: widget.trip['destination']
                                          .toString(),
                                      date: formatDate(day),
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.map_outlined),
                                label: Text(valid ? 'Mapa planu' : 'Mapa dnia'),
                              ),
                          ],
                        );
                      },
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => openAddAttraction(day),
                        icon: const Icon(Icons.add),
                        label: const Text('Dodaj miejsce'),
                      ),
                    ),
                    const Divider(height: 32),
                    OutlinedButton(
                      onPressed: rows.isEmpty
                          ? null
                          : () => openDayPlanner(day, rows),
                      child: const Text('Dobierz atrakcje do czasu'),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: gps < 2
                          ? null
                          : () => openRouteOptimization(day, rows),
                      child: const Text('Optymalizuj trasę'),
                    ),
                    if (gps < 2)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'Do optymalizacji dodaj dwa miejsca ze współrzędnymi GPS.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
