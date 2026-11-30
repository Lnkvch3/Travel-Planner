import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../algorithms/route_optimizer.dart';

class RouteMapScreen extends StatelessWidget {
  final List<RoutePoint> points;

  const RouteMapScreen({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final coordinates = points
        .map((p) => LatLng(p.latitude, p.longitude))
        .toList();

    // W trasie A -> A punkt początkowy występuje
    // ponownie na końcu. Nie tworzymy drugiego znacznika.
    final markerPoints =
        points.isNotEmpty &&
            points.length > 1 &&
            points.first.id == points.last.id
        ? points.sublist(0, points.length - 1)
        : points;

    return Scaffold(
      appBar: AppBar(title: const Text('Mapa trasy')),
      body: points.isEmpty
          ? const Center(child: Text('Brak punktów do wyświetlenia'))
          : FlutterMap(
              options: MapOptions(
                initialCameraFit: CameraFit.coordinates(
                  coordinates: coordinates,
                  padding: const EdgeInsets.all(55),
                ),
              ),
              children: [
                // PODKŁAD MAPY
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.travel_planner',
                ),

                // LINIA ZOPTYMALIZOWANEJ TRASY
                if (coordinates.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: coordinates,
                        color: const Color(0xFF914D70),
                        strokeWidth: 5,
                      ),
                    ],
                  ),

                // PONUMEROWANE ATRAKCJE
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
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 5),
                              ],
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: i == 0 ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
    );
  }
}
