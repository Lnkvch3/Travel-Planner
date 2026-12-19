import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import 'travel_design.dart';

LatLng? pointOf(dynamic item) {
  final lat = double.tryParse(item['latitude'].toString());
  final lon = double.tryParse(item['longitude'].toString());
  if (lat == null ||
      lon == null ||
      !lat.isFinite ||
      !lon.isFinite ||
      lat.abs() > 85.05113 ||
      lon.abs() > 180) {
    return null;
  }
  return LatLng(lat, lon);
}

class DailyMap extends StatefulWidget {
  final List<dynamic> rows;
  final Map<String, dynamic>? plan;
  final String title, date;
  const DailyMap({
    super.key,
    required this.rows,
    required this.plan,
    required this.title,
    required this.date,
  });
  @override
  State<DailyMap> createState() => _DailyMapState();
}

class _DailyMapState extends State<DailyMap> {
  late final pins = <LatLng, List<int>>{};
  late final points = <LatLng>[];
  late Future<List<LatLng>> geometry;
  bool get routed => widget.plan?['include_travel_time'] == true;

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < widget.rows.length; i++) {
      final point = pointOf(widget.rows[i]);
      if (point == null) continue;
      pins.putIfAbsent(point, () => []).add(i);
      points.add(point);
    }
    geometry = fetch();
  }

  Future<List<LatLng>> fetch() async {
    if (!routed || pins.length < 2 || points.length != widget.rows.length) {
      return [];
    }
    final path = [
      ...points,
      if (widget.plan?['return_to_start'] == true) points.first,
    ];
    final response = await ApiService.client
        .post(
          Uri.parse('${ApiService.baseUrl}/routes/directions'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'profile': widget.plan?['transport_profile'],
            'locations': [
              for (final p in path) [p.longitude, p.latitude],
            ],
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Brak trasy');
    }
    dynamic data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is Map && data['features'] is List) data = data['features'].first;
    if (data is Map) data = data['geometry'] ?? data['coordinates'];
    if (data is Map) data = data['coordinates'];
    return [
      for (final p in data as List)
        LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final km = ((widget.plan?['distance_km'] as num?) ?? 0)
        .toStringAsFixed(2)
        .replaceAll('.', ',');
    final minutes = (((widget.plan?['travel_seconds'] as num?) ?? 0) / 60)
        .ceil();
    final missing = widget.rows.length - points.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.date)),
      body: SafeArea(
        child: FutureBuilder<List<LatLng>>(
          future: geometry,
          builder: (context, s) {
            final line = s.data ?? <LatLng>[];
            final bounds = [...pins.keys, ...line];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
                  child: Text(
                    routed ? 'Trasa dnia' : 'Mapa dnia',
                    style: heading.copyWith(fontSize: 32),
                  ),
                ),
                Expanded(
                  child: FlutterMap(
                    key: ValueKey(line.length),
                    options: MapOptions(
                      initialCenter: points.first,
                      initialZoom: 15,
                      initialCameraFit: pins.length < 2
                          ? null
                          : CameraFit.coordinates(
                              coordinates: bounds,
                              padding: const EdgeInsets.all(42),
                              maxZoom: 16,
                            ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'pl.lnkvch.travelplanner',
                      ),
                      if (line.length > 1)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: line,
                              strokeWidth: 5,
                              color: coral,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          for (final entry in pins.entries)
                            Marker(
                              point: entry.key,
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Material(
                                  shape: const CircleBorder(
                                    side: BorderSide(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                  color: const Color(0xffb74738),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              entry.value
                                                  .map(
                                                    (i) =>
                                                        "${i + 1}. ${widget.rows[i]['name']}",
                                                  )
                                                  .join('\n'),
                                            ),
                                          ),
                                        );
                                    },
                                    child: SizedBox.square(
                                      dimension: 36,
                                      child: Center(
                                        child: Text(
                                          '${entry.value.first + 1}${entry.value.length > 1 ? "+" : ""}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      RichAttributionWidget(
                        attributions: const [
                          TextSourceAttribution('OpenStreetMap contributors'),
                        ],
                      ),
                    ],
                  ),
                ),
                if (s.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        routed
                            ? '$km km   ·   $minutes min w drodze'
                            : 'Miejsca na mapie · ${points.length}',
                      ),
                      if (missing > 0) Text('Bez współrzędnych GPS · $missing'),
                      if (routed &&
                          pins.length > 1 &&
                          missing == 0 &&
                          s.connectionState == ConnectionState.done &&
                          line.length < 2)
                        TextButton(
                          onPressed: () => setState(() => geometry = fetch()),
                          child: const Text('Brak przebiegu trasy. Ponów'),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
