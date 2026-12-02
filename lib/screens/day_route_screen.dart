import 'package:flutter/material.dart';

import '../algorithms/route_optimizer.dart';
import '../algorithms/route_matrix.dart';
import '../services/api_service.dart';
import 'route_map_screen.dart';

enum TravelMode { walking, driving, cycling }

extension TravelModeDetails on TravelMode {
  String get label {
    switch (this) {
      case TravelMode.walking:
        return 'Pieszo';
      case TravelMode.driving:
        return 'Samochodem';
      case TravelMode.cycling:
        return 'Rowerem';
    }
  }

  String get profile {
    switch (this) {
      case TravelMode.walking:
        return 'foot-walking';
      case TravelMode.driving:
        return 'driving-car';
      case TravelMode.cycling:
        return 'cycling-regular';
    }
  }

  IconData get icon {
    switch (this) {
      case TravelMode.walking:
        return Icons.directions_walk;
      case TravelMode.driving:
        return Icons.directions_car;
      case TravelMode.cycling:
        return Icons.directions_bike;
    }
  }
}

enum OptimizationMethod { distance, duration, haversine }

extension OptimizationMethodDetails on OptimizationMethod {
  String get label {
    switch (this) {
      case OptimizationMethod.distance:
        return 'Najkrótsza odległość drogowa';
      case OptimizationMethod.duration:
        return 'Najkrótszy czas podróży';
      case OptimizationMethod.haversine:
        return 'Odległość w linii prostej';
    }
  }
}

class DayRouteScreen extends StatefulWidget {
  final String date;
  final List<RoutePoint> attractions;

  const DayRouteScreen({
    super.key,
    required this.date,
    required this.attractions,
  });

  @override
  State<DayRouteScreen> createState() => _DayRouteScreenState();
}

class _DayRouteScreenState extends State<DayRouteScreen> {
  bool returnToStart = true;
  bool isLoading = false;

  String? startId;
  String? endId;
  String? errorMessage;

  TravelMode selectedMode = TravelMode.walking;

  OptimizationMethod selectedMethod = OptimizationMethod.duration;

  OptimizedRoute? optimizedRoute;

  double? originalDistance;
  double? originalDuration;

  final Map<String, RouteMatrix> matrixCache = {};

  @override
  void initState() {
    super.initState();

    if (widget.attractions.isNotEmpty) {
      startId = widget.attractions.first.id;
    }

    if (widget.attractions.length > 1) {
      endId = widget.attractions.last.id;
    }
  }

  void clearResult() {
    optimizedRoute = null;
    originalDistance = null;
    originalDuration = null;
    errorMessage = null;
  }

  Future<RouteMatrix> loadMatrix(
    List<RoutePoint> points,
    TravelMode mode,
  ) async {
    final cacheKey = mode.profile;

    final cached = matrixCache[cacheKey];

    if (cached != null) {
      return cached;
    }

    if (points.length > 50) {
      throw StateError(
        'Jednorazowa optymalizacja obsługuje '
        'maksymalnie 50 punktów.',
      );
    }

    final locations = points.map((point) {
      return [point.longitude, point.latitude];
    }).toList();

    final json = await ApiService.getRouteMatrix(
      locations: locations,
      profile: mode.profile,
    );

    final matrix = RouteMatrix.fromJson(
      pointIds: points.map((p) => p.id).toList(),
      json: json,
    );

    if (matrix.profile != mode.profile) {
      throw StateError('Otrzymano macierz dla innego środka transportu.');
    }

    matrixCache[cacheKey] = matrix;

    return matrix;
  }

  Future<void> optimizeRoute() async {
    if (startId == null || isLoading) return;

    final points = widget.attractions;

    final start = points.firstWhere((point) => point.id == startId);

    RoutePoint? end;

    if (!returnToStart) {
      if (endId == null || endId == startId) {
        return;
      }

      end = points.firstWhere((point) => point.id == endId);
    }

    final middle = points.where((point) {
      return point.id != start.id && (returnToStart || point.id != end?.id);
    }).toList();

    final initialPoints = <RoutePoint>[
      start,
      ...middle,
      if (returnToStart) start else end!,
    ];

    setState(() {
      clearResult();
      isLoading = true;
    });

    try {
      RouteMatrix? matrix;

      if (selectedMethod != OptimizationMethod.haversine) {
        matrix = await loadMatrix(points, selectedMode);
      }

      final criterion = selectedMethod == OptimizationMethod.duration
          ? RouteCriterion.duration
          : RouteCriterion.distance;

      final initialDistance = RouteOptimizer.routeDistance(
        initialPoints,
        matrix: matrix,
      );

      final initialDuration = RouteOptimizer.routeDuration(
        initialPoints,
        matrix: matrix,
      );

      final result = RouteOptimizer.optimize(
        start: start,
        attractions: middle,
        end: end,
        returnToStart: returnToStart,
        matrix: matrix,
        criterion: criterion,
      );

      if (!mounted) return;

      setState(() {
        originalDistance = initialDistance;
        originalDuration = initialDuration;
        optimizedRoute = result;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  String formatDistance(double? distance) {
    if (distance == null || !distance.isFinite) {
      return 'Niedostępna';
    }

    return '${distance.toStringAsFixed(2)} km';
  }

  String formatDuration(double? seconds) {
    if (seconds == null || !seconds.isFinite) {
      return 'Niedostępny';
    }

    final minutes = (seconds / 60).round();

    final hours = minutes ~/ 60;
    final remaining = minutes % 60;

    if (hours == 0) {
      return '$remaining min';
    }

    return '$hours godz. $remaining min';
  }

  double? get improvementPercent {
    if (optimizedRoute == null) return null;

    final before = selectedMethod == OptimizationMethod.duration
        ? originalDuration
        : originalDistance;

    final after = selectedMethod == OptimizationMethod.duration
        ? optimizedRoute!.durationSeconds
        : optimizedRoute!.distanceKm;

    if (before == null ||
        after == null ||
        !before.isFinite ||
        !after.isFinite ||
        before <= 0) {
      return null;
    }

    return ((before - after) / before) * 100;
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.attractions;

    final canOptimize =
        !isLoading &&
        points.length >= 2 &&
        startId != null &&
        (returnToStart || (endId != null && endId != startId));

    return Scaffold(
      appBar: AppBar(title: const Text('Optymalizacja trasy')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Plan zwiedzania: ${widget.date}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(
            'Atrakcje ze współrzędnymi GPS: '
            '${points.length}',
          ),

          const SizedBox(height: 24),

          const Text(
            'Kryterium optymalizacji',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          DropdownButtonFormField<OptimizationMethod>(
            initialValue: selectedMethod,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: OptimizationMethod.values.map((method) {
              return DropdownMenuItem(value: method, child: Text(method.label));
            }).toList(),
            onChanged: isLoading
                ? null
                : (value) {
                    if (value == null) return;

                    setState(() {
                      selectedMethod = value;
                      clearResult();
                    });
                  },
          ),

          if (selectedMethod != OptimizationMethod.haversine) ...[
            const SizedBox(height: 24),

            const Text(
              'Sposób podróżowania',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            RadioGroup<TravelMode>(
              groupValue: selectedMode,
              onChanged: (value) {
                if (value == null || isLoading) return;

                setState(() {
                  selectedMode = value;
                  clearResult();
                });
              },
              child: Column(
                children: TravelMode.values.map((mode) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: RadioListTile<TravelMode>(
                      value: mode,
                      enabled: !isLoading,
                      selected: selectedMode == mode,
                      title: Row(
                        children: [
                          Icon(mode.icon),
                          const SizedBox(width: 12),
                          Expanded(child: Text(mode.label)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const SizedBox(height: 20),

          const Text(
            'Punkt startowy',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<String>(
            key: ValueKey('start-$startId'),
            initialValue: startId,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: points.map((point) {
              return DropdownMenuItem(
                value: point.id,
                child: Text(point.name, overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: isLoading
                ? null
                : (value) {
                    setState(() {
                      startId = value;
                      clearResult();
                    });
                  },
          ),

          const SizedBox(height: 20),

          SwitchListTile(
            title: const Text('Powrót do punktu startowego'),
            subtitle: Text(returnToStart ? 'Trasa A → A' : 'Trasa A → B'),
            value: returnToStart,
            onChanged: isLoading
                ? null
                : (value) {
                    setState(() {
                      returnToStart = value;
                      clearResult();
                    });
                  },
          ),

          if (!returnToStart) ...[
            const SizedBox(height: 16),

            const Text(
              'Punkt końcowy',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              key: ValueKey('end-$endId'),
              initialValue: endId,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: points.map((point) {
                return DropdownMenuItem(
                  value: point.id,
                  child: Text(point.name, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: isLoading
                  ? null
                  : (value) {
                      setState(() {
                        endId = value;
                        clearResult();
                      });
                    },
            ),

            if (startId == endId)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Punkt końcowy musi być inny '
                  'niż punkt startowy.',
                ),
              ),
          ],

          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: canOptimize ? optimizeRoute : null,
            icon: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.route),
            label: Text(
              isLoading ? 'Obliczanie trasy...' : 'Optymalizuj trasę',
            ),
          ),

          if (points.length < 2)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Dodaj co najmniej dwie atrakcje '
                'ze współrzędnymi GPS.',
              ),
            ),

          if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),

          if (optimizedRoute != null) ...[
            const SizedBox(height: 30),

            const Text(
              'Wynik optymalizacji',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedMethod.label,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    if (selectedMethod != OptimizationMethod.haversine)
                      Text(selectedMode.label),

                    const Divider(height: 28),

                    const Text(
                      'Odległość',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),

                    Text(
                      'Przed: '
                      '${formatDistance(originalDistance)}',
                    ),

                    Text(
                      'Po: '
                      '${formatDistance(optimizedRoute!.distanceKm)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    if (optimizedRoute!.durationSeconds != null) ...[
                      const Divider(height: 28),

                      const Text(
                        'Czas przemieszczania',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),

                      Text(
                        'Przed: '
                        '${formatDuration(originalDuration)}',
                      ),

                      Text(
                        'Po: '
                        '${formatDuration(optimizedRoute!.durationSeconds)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],

                    if (improvementPercent != null) ...[
                      const Divider(height: 28),

                      Text(
                        'Poprawa wybranego kryterium: '
                        '${improvementPercent!.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    Text(
                      selectedMethod == OptimizationMethod.haversine
                          ? 'Źródło: wzór Haversine.'
                          : 'Źródło: macierz OpenRouteService. '
                                'Czas nie obejmuje zwiedzania atrakcji.',
                      style: const TextStyle(fontSize: 12),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Algorytmy: Nearest Neighbor + 2-opt.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RouteMapScreen(
                      points: optimizedRoute!.points,
                      profile: selectedMethod == OptimizationMethod.haversine
                          ? null
                          : selectedMode.profile,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.map_outlined),
              label: const Text('Pokaż trasę na mapie'),
            ),

            const SizedBox(height: 16),

            const Text(
              'Kolejność zwiedzania',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),

            ...optimizedRoute!.points.asMap().entries.map((entry) {
              return ListTile(
                leading: CircleAvatar(child: Text('${entry.key + 1}')),
                title: Text(entry.value.name),
              );
            }),
          ],
        ],
      ),
    );
  }
}
