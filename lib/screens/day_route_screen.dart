import 'package:flutter/material.dart';

import '../algorithms/route_optimizer.dart';
import 'route_map_screen.dart';

enum TravelMode { walking, driving, publicTransport }

extension TravelModeDetails on TravelMode {
  String get label {
    switch (this) {
      case TravelMode.walking:
        return 'Pieszo';
      case TravelMode.driving:
        return 'Samochodem';
      case TravelMode.publicTransport:
        return 'Pieszo + komunikacja miejska';
    }
  }

  IconData get icon {
    switch (this) {
      case TravelMode.walking:
        return Icons.directions_walk;
      case TravelMode.driving:
        return Icons.directions_car;
      case TravelMode.publicTransport:
        return Icons.directions_transit;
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
  String? startId;
  String? endId;

  TravelMode selectedMode = TravelMode.walking;

  OptimizedRoute? optimizedRoute;
  double? originalDistance;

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
  }

  void optimizeRoute() {
    if (startId == null) return;

    final start = widget.attractions.firstWhere((point) => point.id == startId);

    RoutePoint? end;

    if (!returnToStart) {
      if (endId == null || endId == startId) return;

      end = widget.attractions.firstWhere((point) => point.id == endId);
    }

    final middle = widget.attractions.where((point) {
      return point.id != start.id && (returnToStart || point.id != end?.id);
    }).toList();

    final initialPoints = <RoutePoint>[
      start,
      ...middle,
      if (returnToStart) start else end!,
    ];

    final initialDistance = RouteOptimizer.routeDistance(initialPoints);

    final result = RouteOptimizer.optimize(
      start: start,
      attractions: middle,
      end: end,
      returnToStart: returnToStart,
    );

    setState(() {
      originalDistance = initialDistance;
      optimizedRoute = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.attractions;

    final canOptimize =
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

          const SizedBox(height: 12),

          Text('Atrakcje ze współrzędnymi GPS: ${points.length}'),

          const SizedBox(height: 24),

          const Text(
            'Sposób podróżowania',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          ...TravelMode.values.map((mode) {
            final isSelected = selectedMode == mode;

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: RadioListTile<TravelMode>(
                title: Row(
                  children: [
                    Icon(mode.icon),
                    const SizedBox(width: 12),
                    Expanded(child: Text(mode.label)),
                  ],
                ),
                value: mode,
                groupValue: selectedMode,
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    selectedMode = value;
                    clearResult();
                  });
                },
                selected: isSelected,
              ),
            );
          }),

          const SizedBox(height: 12),

          const Text(
            'Punkt startowy',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<String>(
            key: ValueKey('start-$startId'),
            initialValue: startId,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: points.map((point) {
              return DropdownMenuItem(value: point.id, child: Text(point.name));
            }).toList(),
            onChanged: (value) {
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
            onChanged: (value) {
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
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: points.map((point) {
                return DropdownMenuItem(
                  value: point.id,
                  child: Text(point.name),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  endId = value;
                  clearResult();
                });
              },
            ),
          ],

          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: canOptimize ? optimizeRoute : null,
            icon: const Icon(Icons.route),
            label: const Text('Optymalizuj trasę'),
          ),

          if (points.length < 2) ...[
            const SizedBox(height: 12),
            const Text(
              'Dodaj co najmniej dwie atrakcje '
              'ze współrzędnymi GPS.',
            ),
          ],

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
                  children: [
                    Row(
                      children: [
                        Icon(selectedMode.icon),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selectedMode.label,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text('Przed: ${originalDistance!.toStringAsFixed(2)} km'),

                    const SizedBox(height: 8),

                    Text(
                      'Po: ${optimizedRoute!.distanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Odległości w linii prostej. '
                      'Rzeczywiste trasy dla wybranego '
                      'transportu dodamy w kolejnym etapie.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          RouteMapScreen(points: optimizedRoute!.points),
                    ),
                  );
                },
                icon: const Icon(Icons.map_outlined),
                label: const Text('Pokaż trasę na mapie'),
              ),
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
