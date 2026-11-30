
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Centrum Pragi
    const prague = LatLng(50.0875, 14.4213);

    // Przykładowe atrakcje
    final attractions = [
      {
        'name': 'Most Karola',
        'location': const LatLng(50.0865, 14.4114),
      },
      {
        'name': 'Rynek Staromiejski',
        'location': const LatLng(50.0870, 14.4208),
      },
      {
        'name': 'Zamek na Hradczanach',
        'location': const LatLng(50.0911, 14.4016),
      },
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapa podróży'),
        centerTitle: true,
      ),
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: prague,
          initialZoom: 13,
        ),
        children: [
          TileLayer(
            urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.travel_planner',
          ),
          MarkerLayer(
            markers: attractions.map((attraction) {
              return Marker(
                point: attraction['location'] as LatLng,
                width: 50,
                height: 50,
                child: Tooltip(
                  message: attraction['name'] as String,
                  child: const Icon(
                    Icons.location_on,
                    size: 42,
                    color: Colors.red,
                  ),
                ),
              );
            }).toList(),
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
