import 'package:flutter/material.dart';

import '../algorithms/knapsack.dart';
import '../algorithms/route_optimizer.dart';
import '../services/api_service.dart';
import 'day_route_screen.dart';
import '../algorithms/day_plan_optimizer.dart';
import '../algorithms/route_matrix.dart';
import 'route_map_screen.dart';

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
  DayPlanResult? optimizedDayPlan;

  bool includeTravelTime = false;
  bool isGeneratingPlan = false;
  bool returnToStart = true;

  String transportProfile = 'foot-walking';

  String? startPointId;
  String? endPointId;
  String? generationError;

  bool isLoadingPlan = false;
  bool isSavingPlan = false;
  bool isPlanSaved = false;
  bool hasUnsavedChanges = false;

  String? loadError;

  bool get canPersistPlan => widget.tripId != null && widget.planDate != null;

  bool get isBusy => isLoadingPlan || isSavingPlan || isGeneratingPlan;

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
    } on StaleDayPlanException {
      if (!mounted) return;

      setState(() {
        invalidatePlan();
        loadError = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Zapisany plan jest nieaktualny. '
            'Wygeneruj plan ponownie.',
          ),
        ),
      );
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
    final minutes = (data['available_minutes'] as num).toInt();
    final extended = data['include_travel_time'] as bool? ?? false;
    final profile = data['transport_profile'] as String? ?? 'foot-walking';
    final closed = data['return_to_start'] as bool? ?? true;
    final start = data['start_attraction_id']?.toString();
    final end = data['end_attraction_id']?.toString();
    final restoredDurations = Map<String, int>.from(durations);
    final restoredScores = Map<String, double>.from(scores);
    for (final preference in preferences) {
      final id = preference['attraction_id'].toString();
      if (!restoredDurations.containsKey(id)) continue;
      restoredDurations[id] = (preference['duration_minutes'] as num).toInt();
      restoredScores[id] = (preference['priority'] as num).toDouble();
    }
    final options = <String, AttractionOption>{};
    for (final attraction in widget.attractions) {
      final id = attraction['id'].toString();
      options[id] = AttractionOption(
        id: id,
        name: attraction['name'].toString(),
        durationMinutes: restoredDurations[id]!,
        score: restoredScores[id]!,
      );
    }
    final selected = <AttractionOption>[];
    for (final id in selectedIds) {
      final option = options[id];
      if (option == null) {
        throw StateError('Zapisany plan zawiera nieaktualne atrakcje.');
      }
      selected.add(option);
    }
    final visitMinutes = selected.fold<int>(
      0,
      (sum, a) => sum + a.durationMinutes,
    );
    final totalScore = selected.fold<double>(0, (sum, a) => sum + a.score);
    DayPlanResult? restored;
    if (extended) {
      final points = {for (final point in allRoutePoints) point.id: point};
      final route = <RoutePoint>[];
      for (final id in selectedIds) {
        final point = points[id];
        if (point == null) {
          throw StateError(
            'Nie można odtworzyć współrzędnych zapisanej trasy.',
          );
        }
        route.add(point);
      }
      if (route.isEmpty || start == null || route.first.id != start) {
        throw StateError('Niepoprawny punkt początkowy zapisanej trasy.');
      }
      if (closed) {
        if (end != start) throw StateError('Niepoprawna trasa zamknięta.');
        if (route.length > 1) route.add(route.first);
      } else if (end == null || end == start || route.last.id != end) {
        throw StateError('Niepoprawny punkt końcowy zapisanej trasy.');
      }
      restored = DayPlanResult(
        selectedAttractions: selected,
        route: route,
        visitMinutes: visitMinutes,
        travelSeconds: (data['travel_seconds'] as num?)?.toDouble() ?? 0.0,
        distanceKm: (data['distance_km'] as num?)?.toDouble() ?? 0.0,
        totalScore: totalScore,
        availableMinutes: minutes,
      );
      if (!restored.isFeasible) {
        throw StateError('Zapisany plan przekracza dostępny czas.');
      }
    }
    setState(() {
      availableHours = minutes / 60;
      durations
        ..clear()
        ..addAll(restoredDurations);
      scores
        ..clear()
        ..addAll(restoredScores);
      includeTravelTime = extended;
      transportProfile = profile;
      returnToStart = closed;
      startPointId = start;
      endPointId = closed ? null : end;
      result = KnapsackResult(
        selectedAttractions: selected,
        totalMinutes: visitMinutes,
        totalScore: totalScore,
      );
      optimizedDayPlan = restored;
      generationError = null;
      loadError = null;
      isPlanSaved = true;
      hasUnsavedChanges = false;
    });
  }

  // =====================================
  // GENEROWANIE PLANU - KNAPSACK
  // =====================================

  Future<void> generatePlan() async {
    if (isBusy) return;

    if (!includeTravelTime) {
      setState(() {
        optimizedDayPlan = null;
        generationError = null;

        result = Knapsack.optimize(
          attractions: attractionOptions,
          availableMinutes: (availableHours * 60).round(),
        );

        isPlanSaved = false;
        hasUnsavedChanges = true;
      });

      return;
    }

    setState(() {
      isGeneratingPlan = true;
      generationError = null;
      result = null;
      optimizedDayPlan = null;
      isPlanSaved = false;
      hasUnsavedChanges = true;
    });

    try {
      final points = allRoutePoints;

      if (points.isEmpty) {
        throw StateError('Brak atrakcji z poprawnymi współrzędnymi.');
      }

      if (points.length != attractionOptions.length) {
        throw StateError('Nie wszystkie atrakcje mają poprawne współrzędne.');
      }

      if (points.length > 50) {
        throw StateError(
          'Aktualnie można planować trasę '
          'dla maksymalnie 50 punktów.',
        );
      }

      final pointsById = {for (final point in points) point.id: point};

      final start = pointsById[startPointId] ?? points.first;

      final end = returnToStart ? null : pointsById[endPointId];

      if (!returnToStart && (end == null || end.id == start.id)) {
        throw StateError('Wybierz inny punkt końcowy.');
      }

      final RouteMatrix matrix;

      if (points.length == 1) {
        matrix = RouteMatrix(
          pointIds: [points.first.id],
          distances: [
            [0.0],
          ],
          durations: [
            [0.0],
          ],
          profile: transportProfile,
        );
      } else {
        final data = await ApiService.getRouteMatrix(
          locations: points.map((point) {
            return [point.longitude, point.latitude];
          }).toList(),
          profile: transportProfile,
        );

        matrix = RouteMatrix.fromJson(
          pointIds: points.map((point) => point.id).toList(),
          json: data,
        );

        if (matrix.profile != transportProfile) {
          throw StateError('Niezgodny profil transportu.');
        }
      }

      if (!mounted) return;

      final plan = DayPlanOptimizer.optimize(
        attractions: attractionOptions,
        points: points,
        matrix: matrix,
        availableMinutes: (availableHours * 60).round(),
        start: start,
        end: end,
        returnToStart: returnToStart,
      );

      setState(() {
        optimizedDayPlan = plan;

        result = KnapsackResult(
          selectedAttractions: plan.selectedAttractions,
          totalMinutes: plan.visitMinutes,
          totalScore: plan.totalScore,
        );

        isPlanSaved = false;
        hasUnsavedChanges = true;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        generationError = 'Nie udało się wygenerować planu: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          isGeneratingPlan = false;
        });
      }
    }
  }

  void invalidatePlan() {
    result = null;
    optimizedDayPlan = null;
    generationError = null;
    isPlanSaved = false;
    hasUnsavedChanges = true;
  }

  // =====================================
  // ZAPIS PLANU DO POSTGRESQL
  // =====================================
  Future<void> savePlan() async {
    final plan = result;
    final optimized = optimizedDayPlan;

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

      final isExtended = optimized != null;

      int? savedStartId;
      int? savedEndId;

      if (optimized != null) {
        if (optimized.route.isEmpty || !optimized.isFeasible) {
          throw StateError('Niepoprawna trasa do zapisania.');
        }

        savedStartId = int.parse(optimized.route.first.id);

        savedEndId = returnToStart
            ? savedStartId
            : int.parse(optimized.route.last.id);
      }

      final savedPlan = await ApiService.saveDayPlan(
        tripId: widget.tripId!,
        planDate: widget.planDate!,
        availableMinutes: (availableHours * 60).round(),
        preferences: preferences,
        selectedAttractionIds: selectedIds,
        includeTravelTime: isExtended,
        transportProfile: isExtended ? transportProfile : null,
        returnToStart: isExtended ? returnToStart : true,
        startAttractionId: savedStartId,
        endAttractionId: savedEndId,
        travelSeconds: optimized?.travelSeconds ?? 0.0,
        distanceKm: optimized?.distanceKm ?? 0.0,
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

  List<RoutePoint> get allRoutePoints {
    final points = <RoutePoint>[];

    for (final attraction in widget.attractions) {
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
          id: attraction['id'].toString(),
          name: attraction['name'].toString(),
          latitude: lat,
          longitude: lon,
        ),
      );
    }

    return points;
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

  Widget buildPlanningSettings() {
    final points = allRoutePoints;

    final startId = points.any((p) => p.id == startPointId)
        ? startPointId
        : points.isNotEmpty
        ? points.first.id
        : null;

    final endPoints = points.where((point) => point.id != startId).toList();

    final endId = endPoints.any((p) => p.id == endPointId) ? endPointId : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Metoda planowania',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Uwzględnij czas przemieszczania'),
              subtitle: Text(
                includeTravelTime
                    ? 'Rozszerzona optymalizacja planu'
                    : 'Klasyczny problem plecakowy',
              ),
              value: includeTravelTime,
              onChanged: isBusy
                  ? null
                  : (value) {
                      setState(() {
                        includeTravelTime = value;
                        invalidatePlan();
                      });
                    },
            ),

            if (includeTravelTime) ...[
              const Divider(),

              const Text(
                'Środek transportu',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in [
                    ('foot-walking', 'Pieszo', Icons.directions_walk),
                    ('driving-car', 'Samochód', Icons.directions_car),
                    ('cycling-regular', 'Rower', Icons.directions_bike),
                  ])
                    ChoiceChip(
                      avatar: Icon(mode.$3, size: 18),
                      label: Text(mode.$2),
                      selected: transportProfile == mode.$1,
                      onSelected: isBusy
                          ? null
                          : (selected) {
                              if (!selected) return;

                              setState(() {
                                transportProfile = mode.$1;
                                invalidatePlan();
                              });
                            },
                    ),
                ],
              ),

              const SizedBox(height: 20),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Powrót do punktu początkowego'),
                subtitle: Text(returnToStart ? 'Trasa A–A' : 'Trasa A–B'),
                value: returnToStart,
                onChanged: isBusy || points.length < 2
                    ? null
                    : (value) {
                        setState(() {
                          returnToStart = value;
                          invalidatePlan();
                        });
                      },
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                key: ValueKey('start-$startId'),
                initialValue: startId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Punkt początkowy',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.trip_origin),
                ),
                items: points.map((point) {
                  return DropdownMenuItem(
                    value: point.id,
                    child: Text(point.name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: isBusy
                    ? null
                    : (value) {
                        setState(() {
                          startPointId = value;

                          if (endPointId == value) {
                            endPointId = null;
                          }

                          invalidatePlan();
                        });
                      },
              ),

              if (!returnToStart) ...[
                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  key: ValueKey('end-$startId-$endId'),
                  initialValue: endId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Punkt końcowy',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.flag),
                  ),
                  items: endPoints.map((point) {
                    return DropdownMenuItem(
                      value: point.id,
                      child: Text(point.name, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: isBusy
                      ? null
                      : (value) {
                          setState(() {
                            endPointId = value;
                            invalidatePlan();
                          });
                        },
                ),
              ],

              const SizedBox(height: 12),

              const Text(
                'Wybrane punkty początkowe i końcowe '
                'są obowiązkowymi elementami planu.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),

              if (points.length != widget.attractions.length)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Nie wszystkie atrakcje mają '
                    'poprawne współrzędne.',
                    style: TextStyle(color: Colors.orange),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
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

    final optimized = optimizedDayPlan;

    final remainingMinutes = optimized != null
        ? optimized.remainingMinutes.floor()
        : availableMinutes - plan.totalMinutes;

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
            if (optimized != null) ...[
              Text(
                'Czas przemieszczania: '
                '${formatDuration(optimized.travelMinutes.ceil())}',
              ),

              Text(
                'Łączny czas planu: '
                '${formatDuration(optimized.totalMinutes.ceil())}',
              ),

              Text(
                'Długość trasy: '
                '${optimized.distanceKm.toStringAsFixed(2)} km',
              ),
            ],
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

            if (optimized == null)
              const Text(
                'Plan nie uwzględnia jeszcze czasu '
                'przemieszczania się między atrakcjami.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              )
            else
              const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Plan mieści się w dostępnym czasie '
                      'według macierzy OpenRouteService.',
                      style: TextStyle(color: Colors.green),
                    ),
                  ),
                ],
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
                onPressed: isBusy
                    ? null
                    : optimized != null
                    ? optimized.route.length >= 2
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => RouteMapScreen(
                                    points: optimized.route,
                                    profile: transportProfile,
                                  ),
                                ),
                              );
                            }
                          : null
                    : routePoints.length >= 2
                    ? optimizeSelectedRoute
                    : null,
                icon: Icon(
                  optimized != null ? Icons.map_outlined : Icons.route,
                ),
                label: Text(
                  optimized != null
                      ? 'Pokaż zaplanowaną trasę na mapie'
                      : 'Optymalizuj wybraną trasę',
                ),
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

                const SizedBox(height: 16),

                buildPlanningSettings(),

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
                  icon: isGeneratingPlan
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.calendar_month),
                  label: Text(
                    isGeneratingPlan
                        ? 'Optymalizowanie planu...'
                        : 'Wygeneruj plan zwiedzania',
                  ),
                ),

                if (generationError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      generationError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                if (result != null) buildResult(),
              ],
            ),
    );
  }
}
