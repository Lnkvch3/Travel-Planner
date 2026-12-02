import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../algorithms/route_optimizer.dart';
import '../services/api_service.dart';

class RouteMapScreen extends StatefulWidget {
  final List<RoutePoint> points;
  final String? profile;

  const RouteMapScreen({super.key, required this.points, this.profile});

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  List<LatLng> routeCoordinates = [];

  bool isLoading = false;
  String? errorMessage;

  double? distanceMeters;
  double? durationSeconds;

  List<LatLng> get attractionCoordinates {
    return widget.points.map((point) {
      return LatLng(point.latitude, point.longitude);
    }).toList();
  }

  @override
  void initState() {
    super.initState();

    if (widget.profile != null && widget.points.length >= 2) {
      loadRoute();
    } else {
      routeCoordinates = attractionCoordinates;
    }
  }

  Future<void> loadRoute() async {
    if (isLoading) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
      routeCoordinates = [];
      distanceMeters = null;
      durationSeconds = null;
    });

    try {
      final locations = widget.points.map((point) {
        return [point.longitude, point.latitude];
      }).toList();

      final data = await ApiService.getRouteDirections(
        locations: locations,
        profile: widget.profile!,
      );

      if (data['profile'] != widget.profile ||
          data['distance_unit'] != 'm' ||
          data['duration_unit'] != 's' ||
          data['locations_count'] != widget.points.length) {
        throw const FormatException('Nieprawidłowa odpowiedź serwera.');
      }

      final rawCoordinates = data['coordinates'] as List;

      final coordinates = rawCoordinates.map<LatLng>((item) {
        final coordinate = item as List;

        if (coordinate.length < 2) {
          throw const FormatException('Nieprawidłowe współrzędne trasy.');
        }

        final longitude = (coordinate[0] as num).toDouble();
        final latitude = (coordinate[1] as num).toDouble();

        if (!latitude.isFinite ||
            !longitude.isFinite ||
            latitude < -90 ||
            latitude > 90 ||
            longitude < -180 ||
            longitude > 180) {
          throw const FormatException('Nieprawidłowe współrzędne GPS.');
        }

        return LatLng(latitude, longitude);
      }).toList();

      if (coordinates.length < 2) {
        throw StateError('Serwer nie zwrócił przebiegu trasy.');
      }

      final distance = (data['distance'] as num).toDouble();
      final duration = (data['duration'] as num).toDouble();

      if (!distance.isFinite ||
          !duration.isFinite ||
          distance < 0 ||
          duration < 0) {
        throw const FormatException('Nieprawidłowe parametry trasy.');
      }

      if (!mounted) return;

      setState(() {
        routeCoordinates = coordinates;
        distanceMeters = distance;
        durationSeconds = duration;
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

  String formatDuration(double seconds) {
    final minutes = (seconds / 60).round();
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;

    if (hours == 0) {
      return '$remaining min';
    }

    return '$hours godz. $remaining min';
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;

    final markerPoints = points.length > 1 && points.first.id == points.last.id
        ? points.sublist(0, points.length - 1)
        : points;

    final fitCoordinates = [...attractionCoordinates, ...routeCoordinates];

    return Scaffold(
      appBar: AppBar(title: const Text('Mapa trasy')),
      body: points.isEmpty
          ? const Center(child: Text('Brak punktów do wyświetlenia'))
          : Column(
              children: [
                if (isLoading) ...[
                  const LinearProgressIndicator(),
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Pobieranie przebiegu trasy...'),
                  ),
                ],

                if (errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: loadRoute,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Spróbuj ponownie'),
                        ),
                      ],
                    ),
                  ),

                if (distanceMeters != null && durationSeconds != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            const Icon(Icons.route),
                            const SizedBox(height: 4),
                            Text(
                              '${(distanceMeters! / 1000).toStringAsFixed(2)} km',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            const Icon(Icons.schedule),
                            const SizedBox(height: 4),
                            Text(
                              formatDuration(durationSeconds!),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                if (widget.profile == null)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Połączenia w linii prostej – Haversine',
                      textAlign: TextAlign.center,
                    ),
                  ),

                Expanded(
                  child: FlutterMap(
                    key: ValueKey(routeCoordinates.length),
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: fitCoordinates,
                        padding: const EdgeInsets.all(55),
                        maxZoom: 16,
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.travel_planner',
                        errorTileCallback: (tile, error, stackTrace) {
                          debugPrint('OSM TILE ERROR: ${tile.coordinates}');
                          debugPrint('OSM ERROR DETAILS: $error');
                        },
                      ),

                      if (routeCoordinates.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: routeCoordinates,
                              color: const Color(0xFF914D70),
                              strokeWidth: 5,
                            ),
                          ],
                        ),

                      MarkerLayer(
                        markers: [
                          for (var i = 0; i < markerPoints.length; i++)
                            Marker(
                              point: LatLng(
                                markerPoints[i].latitude,
                                markerPoints[i].longitude,
                              ),
                              width: 46,
                              height: 46,
                              child: Tooltip(
                                message: markerPoints[i].name,
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? const Color(0xFF914D70)
                                        : const Color(0xFFFFD6E5),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 5,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: i == 0
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),

                      RichAttributionWidget(
                        attributions: [
                          const TextSourceAttribution(
                            'OpenStreetMap contributors',
                          ),
                          if (widget.profile != null)
                            const TextSourceAttribution('openrouteservice.org'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
