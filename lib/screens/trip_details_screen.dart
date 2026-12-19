import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import 'travel_design.dart';
import 'trip_expenses_screen.dart';
import 'trip_route_screen.dart';

class TripDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> trip;
  const TripDetailsScreen({super.key, required this.trip});
  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  late Future<List<String>> members;
  late Future<List<dynamic>> places;
  int get id => widget.trip['id'] as int;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<List<String>> names() async {
    final url = Uri.parse('${ApiService.baseUrl}/trips/$id/participants');
    final response = await ApiService.client
        .get(url)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Błąd pobierania uczestników');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return data
        .map<String>((e) => e['username'].toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  void load() {
    members = names();
    places = ApiService.getAttractions(id);
  }

  Future<void> open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(load);
  }

  void plan() => open(TripRouteScreen(trip: widget.trip));
  void finances() => open(TripExpensesScreen(trip: widget.trip));

  void showMap(List<dynamic> rows) {
    final pins = <LatLng, List<String>>{};
    for (final row in rows) {
      final lat = double.tryParse(row['latitude'].toString());
      final lon = double.tryParse(row['longitude'].toString());
      if (lat == null ||
          lon == null ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat.abs() > 85.05113 ||
          lon.abs() > 180) {
        continue;
      }
      pins.putIfAbsent(LatLng(lat, lon), () => []).add(row['name'].toString());
    }
    if (pins.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dodaj atrakcję ze współrzędnymi w planie dnia.'),
        ),
      );
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => _TripMap(pins)));
  }

  Widget tile(
    String title,
    IconData icon,
    Color ink,
    Color background,
    VoidCallback? tap,
  ) => Expanded(
    child: Material(
      color: background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, size: 38, color: tap == null ? Colors.grey : ink),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: heading.copyWith(fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    const pink = Color(0xfffcebe6);
    const peach = Color(0xfffff3e8);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Szczegóły podróży'),
        actions: [
          IconButton(
            onPressed: () => setState(load),
            tooltip: 'Odśwież',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trip['title'].toString(),
                style: heading.copyWith(fontSize: 38),
              ),
              if (trip['destination'] != trip['title'])
                Text(trip['destination'].toString()),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 21),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      travelDates(trip),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if ((trip['description'] ?? '').toString().trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(trip['description'].toString()),
                ),
              const SizedBox(height: 10),
              FutureBuilder<List<String>>(
                future: members,
                builder: (context, s) {
                  final people = s.data ?? <String>[];
                  return TextButton(
                    onPressed: finances,
                    child: Row(
                      children: [
                        if (people.isEmpty) const Icon(Icons.people_outline),
                        for (final name in people.take(3))
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: name == people.first
                                ? const Color(0xffffbdb6)
                                : const Color(0xffffceb0),
                            foregroundColor: wine,
                            child: Text(name.characters.first.toUpperCase()),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.hasError
                                ? 'Nie udało się pobrać uczestników'
                                : s.connectionState == ConnectionState.waiting
                                ? 'Wczytywanie…'
                                : people.isEmpty
                                ? 'Dodaj uczestników'
                                : people.join(
                                    people.length == 2 ? ' i ' : ', ',
                                  ),
                            style: const TextStyle(color: wine, fontSize: 16),
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: places,
                builder: (context, s) {
                  final rows = s.data ?? [];
                  final first = rows
                      .where((r) => r['visit_date'] == trip['start_date'])
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          tile(
                            'Plan dnia',
                            Icons.calendar_month_outlined,
                            coral,
                            pink,
                            plan,
                          ),
                          const SizedBox(width: 10),
                          tile(
                            'Mapa',
                            Icons.map_outlined,
                            const Color(0xff168777),
                            peach,
                            s.hasData ? () => showMap(rows) : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          tile(
                            'Wydatki',
                            Icons.toll_outlined,
                            const Color(0xffbc7200),
                            peach,
                            finances,
                          ),
                          const SizedBox(width: 10),
                          tile(
                            'Rozliczenia',
                            Icons.swap_horiz_rounded,
                            const Color(0xff883e57),
                            pink,
                            finances,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text('Pierwszy dzień', style: heading),
                      const SizedBox(height: 12),
                      if (s.connectionState == ConnectionState.waiting)
                        const LinearProgressIndicator()
                      else if (s.hasError)
                        TextButton(
                          onPressed: () => setState(load),
                          child: const Text(
                            'Nie udało się pobrać atrakcji. Ponów',
                          ),
                        )
                      else if (first.isEmpty)
                        OutlinedButton.icon(
                          onPressed: plan,
                          icon: const Icon(Icons.add),
                          label: const Text('Zaplanuj pierwszy dzień'),
                        )
                      else
                        for (final row in first)
                          Card(
                            color: const Color(0xfffff7f4),
                            child: ListTile(
                              onTap: plan,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 10,
                              ),
                              leading: const Icon(
                                Icons.place_outlined,
                                color: coral,
                              ),
                              title: Text(
                                row['name'].toString(),
                                style: heading.copyWith(fontSize: 17),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripMap extends StatelessWidget {
  final Map<LatLng, List<String>> pins;
  const _TripMap(this.pins);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mapa atrakcji')),
    body: FlutterMap(
      options: MapOptions(
        initialCenter: pins.keys.first,
        initialZoom: 15,
        initialCameraFit: pins.length < 2
            ? null
            : CameraFit.coordinates(
                coordinates: pins.keys.toList(),
                padding: const EdgeInsets.all(48),
                maxZoom: 16,
              ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'pl.lnkvch.travelplanner',
        ),
        MarkerLayer(
          markers: [
            for (final e in pins.entries)
              Marker(
                point: e.key,
                width: 48,
                height: 48,
                child: IconButton(
                  tooltip: e.value.join(', '),
                  icon: const Icon(
                    Icons.location_on,
                    size: 32,
                    color: Color(0xffba2936),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text(e.value.join(', '))),
                      );
                  },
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
  );
}
