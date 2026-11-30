import 'package:flutter/material.dart';

import '../algorithms/knapsack.dart';
import '../algorithms/route_optimizer.dart';
import '../services/api_service.dart';
import 'day_route_screen.dart';

class DayPlannerScreen extends StatefulWidget {
  final int? tripId;
  final String? planDate;
  final String date;
  final List<dynamic> attractions;

  const DayPlannerScreen({
    super.key,
    this.tripId,
    this.planDate,
    required this.date,
    required this.attractions,
  });

  @override
  State<DayPlannerScreen> createState() => _DayPlannerScreenState();
}

class _DayPlannerScreenState extends State<DayPlannerScreen> {
  double availableHours = 6;

  final Map<String, int> durations = {};
  final Map<String, double> scores = {};

  KnapsackResult? result;

  bool isLoadingPlan = false;
  bool isSavingPlan = false;
  bool isPlanSaved = false;
  bool hasUnsavedChanges = false;

  String? loadError;

  bool get canPersistPlan => widget.tripId != null && widget.planDate != null;

  bool get isBusy => isLoadingPlan || isSavingPlan;

  @override
  void initState() {
    super.initState();

    for (final attraction in widget.attractions) {
      final id = attraction['id'].toString();

      durations[id] = (attraction['duration_minutes'] as num?)?.toInt() ?? 60;

      scores[id] = (attraction['priority'] as num?)?.toDouble() ?? 3;
    }

    if (canPersistPlan) {
      loadSavedPlan();
    }
  }

  // =====================================
  // OPCJE ALGORYTMU KNAPSACK
  // =====================================

  List<AttractionOption> get attractionOptions {
    return widget.attractions.map((attraction) {
      final id = attraction['id'].toString();

      return AttractionOption(
        id: id,
        name: attraction['name'].toString(),
        durationMinutes: durations[id]!,
        score: scores[id]!,
      );
    }).toList();
  }

  // =====================================
  // POBIERANIE ZAPISANEGO PLANU
  // =====================================

  Future<void> loadSavedPlan() async {
    if (!canPersistPlan || isBusy) return;

    setState(() {
      isLoadingPlan = true;
      loadError = null;
    });

    try {
      final data = await ApiService.getDayPlan(
        tripId: widget.tripId!,
        planDate: widget.planDate!,
      );

      if (!mounted) return;

      if (data != null) {
        applySavedPlan(data);
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        loadError = 'Nie udało się pobrać zapisanego planu.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoadingPlan = false;
        });
      }
    }
  }

  // =====================================
  // ODTWARZANIE PLANU Z BAZY
  // =====================================

  void applySavedPlan(Map<String, dynamic> data) {
    final preferences = data['preferences'] as List<dynamic>;

    final selectedIds = (data['selected_attraction_ids'] as List<dynamic>)
        .map((id) => id.toString())
        .toList();

    setState(() {
      availableHours = (data['available_minutes'] as num).toDouble() / 60;

      for (final preference in preferences) {
        final id = preference['attraction_id'].toString();

        if (!durations.containsKey(id)) continue;

        durations[id] = (preference['duration_minutes'] as num).toInt();

        scores[id] = (preference['priority'] as num).toDouble();
      }

      final optionsById = {
        for (final option in attractionOptions) option.id: option,
      };

      final selected = <AttractionOption>[];

      for (final id in selectedIds) {
        final option = optionsById[id];

        if (option != null) {
          selected.add(option);
        }
      }

      result = KnapsackResult(
        selectedAttractions: selected,
        totalMinutes: selected.fold<int>(
          0,
          (sum, attraction) => sum + attraction.durationMinutes,
        ),
        totalScore: selected.fold<double>(
          0,
          (sum, attraction) => sum + attraction.score,
        ),
      );

      isPlanSaved = true;
      hasUnsavedChanges = false;
    });
  }

  // =====================================
  // GENEROWANIE PLANU - KNAPSACK
  // =====================================

  void generatePlan() {
    setState(() {
      result = Knapsack.optimize(
        attractions: attractionOptions,
        availableMinutes: (availableHours * 60).round(),
      );

      isPlanSaved = false;
      hasUnsavedChanges = true;
    });
  }

  void invalidatePlan() {
    result = null;
    isPlanSaved = false;
    hasUnsavedChanges = true;
  }

  // =====================================
  // ZAPIS PLANU DO POSTGRESQL
  // =====================================

  Future<void> savePlan() async {
    final plan = result;

    if (!canPersistPlan || plan == null || isBusy) {
      return;
    }

    setState(() {
      isSavingPlan = true;
    });

    try {
      final preferences = widget.attractions.map((attraction) {
        final id = attraction['id'].toString();

        return <String, dynamic>{
          'attraction_id': int.parse(id),
          'duration_minutes': durations[id]!,
          'priority': scores[id]!.round(),
        };
      }).toList();

      final selectedIds = plan.selectedAttractions
          .map((attraction) => int.parse(attraction.id))
          .toList();

      final savedPlan = await ApiService.saveDayPlan(
        tripId: widget.tripId!,
        planDate: widget.planDate!,
        availableMinutes: (availableHours * 60).round(),
        preferences: preferences,
        selectedAttractionIds: selectedIds,
      );

      if (!mounted) return;

      applySavedPlan(savedPlan);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Plan został zapisany'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nie udało się zapisać planu: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSavingPlan = false;
        });
      }
    }
  }

  // =====================================
  // PUNKTY DO OPTYMALIZACJI TRASY
  // =====================================

  List<RoutePoint> get selectedRoutePoints {
    final selected = result?.selectedAttractions ?? <AttractionOption>[];

    final attractionsById = {
      for (final attraction in widget.attractions)
        attraction['id'].toString(): attraction,
    };

    final points = <RoutePoint>[];

    for (final option in selected) {
      final attraction = attractionsById[option.id];

      if (attraction == null) continue;

      final lat = double.tryParse(attraction['latitude']?.toString() ?? '');

      final lon = double.tryParse(attraction['longitude']?.toString() ?? '');

      if (lat == null ||
          lon == null ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat.abs() > 90 ||
          lon.abs() > 180) {
        continue;
      }

      points.add(
        RoutePoint(
          id: option.id,
          name: option.name,
          latitude: lat,
          longitude: lon,
        ),
      );
    }

    return points;
  }

  void optimizeSelectedRoute() {
    final points = selectedRoutePoints;

    if (points.length < 2) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            DayRouteScreen(date: widget.date, attractions: points),
      ),
    );
  }

  String formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;

    return '$hours godz. $remaining min';
  }

  // =====================================
  // KARTA ATRAKCJI
  // =====================================

  Widget buildAttractionCard(dynamic attraction) {
    final id = attraction['id'].toString();
    final name = attraction['name'].toString();

    final sliderMax = durations[id]! > 240 ? durations[id]!.toDouble() : 240.0;

    final sliderMin = durations[id]! < 15 ? durations[id]!.toDouble() : 15.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.place, color: Color(0xFFB85D85)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Text('Czas zwiedzania: ${durations[id]} min'),

            Slider(
              min: sliderMin,
              max: sliderMax,
              divisions: sliderMin == 15 && sliderMax == 240 ? 15 : null,
              value: durations[id]!.toDouble(),
              label: '${durations[id]} min',
              onChanged: isBusy
                  ? null
                  : (value) {
                      setState(() {
                        durations[id] = value.round();
                        invalidatePlan();
                      });
                    },
            ),

            const Text('Jak bardzo chcesz odwiedzić to miejsce?'),

            const SizedBox(height: 8),

            Wrap(
              spacing: 4,
              children: List.generate(5, (index) {
                final rating = index + 1;

                return IconButton(
                  tooltip: 'Priorytet $rating na 5',
                  onPressed: isBusy
                      ? null
                      : () {
                          setState(() {
                            scores[id] = rating.toDouble();
                            invalidatePlan();
                          });
                        },
                  icon: Icon(
                    rating <= scores[id]! ? Icons.star : Icons.star_border,
                    color: const Color(0xFFB85D85),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // WYNIK ALGORYTMU
  // =====================================

  Widget buildResult() {
    final plan = result!;
    final availableMinutes = (availableHours * 60).round();

    final remainingMinutes = availableMinutes - plan.totalMinutes;

    final routePoints = selectedRoutePoints;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Proponowany plan zwiedzania',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            if (canPersistPlan)
              Row(
                children: [
                  Icon(
                    isPlanSaved ? Icons.check_circle : Icons.info_outline,
                    color: isPlanSaved ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 8),
                  Text(isPlanSaved ? 'Plan zapisany' : 'Plan niezapisany'),
                ],
              ),

            const SizedBox(height: 16),

            Text(
              'Wybrane atrakcje: '
              '${plan.selectedAttractions.length}'
              '/${widget.attractions.length}',
            ),

            Text(
              'Czas zwiedzania: '
              '${formatDuration(plan.totalMinutes)}',
            ),

            Text(
              'Pozostały czas: '
              '${formatDuration(remainingMinutes)}',
            ),

            Text(
              'Łączna punktacja: '
              '${plan.totalScore.toStringAsFixed(0)}',
            ),

            const Divider(height: 32),

            if (plan.selectedAttractions.isEmpty)
              const Text(
                'Żadna atrakcja nie mieści się '
                'w dostępnym czasie.',
              ),

            ...plan.selectedAttractions.map(
              (attraction) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: Text(attraction.name),
                subtitle: Text('${attraction.durationMinutes} min'),
                trailing: Text('${attraction.score.toStringAsFixed(0)} pkt'),
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Plan nie uwzględnia jeszcze czasu '
              'przemieszczania się między atrakcjami.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),

            if (routePoints.length < plan.selectedAttractions.length)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Atrakcje bez poprawnych współrzędnych '
                  'nie zostaną uwzględnione w trasie.',
                ),
              ),

            const SizedBox(height: 16),

            if (canPersistPlan) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: isBusy || isPlanSaved || loadError != null
                      ? null
                      : savePlan,
                  icon: isSavingPlan
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: Text(
                    isSavingPlan
                        ? 'Zapisywanie...'
                        : isPlanSaved
                        ? 'Plan zapisany'
                        : 'Zapisz plan',
                  ),
                ),
              ),

              const SizedBox(height: 8),
            ],

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: routePoints.length >= 2 && !isBusy
                    ? optimizeSelectedRoute
                    : null,
                icon: const Icon(Icons.route),
                label: const Text('Optymalizuj wybraną trasę'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // GŁÓWNY EKRAN
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Zaplanuj zwiedzanie')),

      body: isLoadingPlan
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.date,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (loadError != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(loadError!),
                          TextButton(
                            onPressed: loadSavedPlan,
                            child: const Text('Spróbuj ponownie'),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (hasUnsavedChanges && canPersistPlan)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Masz niezapisane zmiany.',
                      style: TextStyle(color: Colors.orange),
                    ),
                  ),

                const SizedBox(height: 16),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Dostępny czas zwiedzania'),

                        const SizedBox(height: 8),

                        Text(
                          formatDuration((availableHours * 60).round()),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB85D85),
                          ),
                        ),

                        Slider(
                          min: 1,
                          max: 12,
                          divisions: 22,
                          value: availableHours,
                          onChanged: isBusy
                              ? null
                              : (value) {
                                  setState(() {
                                    availableHours = value;
                                    invalidatePlan();
                                  });
                                },
                        ),

                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [Text('1 godz.'), Text('12 godz.')],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Twoje preferencje',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Określ czas zwiedzania i ważność '
                  'każdej atrakcji.',
                ),

                const SizedBox(height: 16),

                ...widget.attractions.map(buildAttractionCard),

                const SizedBox(height: 12),

                FilledButton.icon(
                  onPressed: widget.attractions.isNotEmpty && !isBusy
                      ? generatePlan
                      : null,
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Wygeneruj plan zwiedzania'),
                ),

                const SizedBox(height: 24),

                if (result != null) buildResult(),
              ],
            ),
    );
  }
}
