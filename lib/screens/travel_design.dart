import 'package:flutter/material.dart';

const cream = Color(0xffffffff);
const wine = Color(0xff252323);
const coral = Color(0xffd97868);
const heading = TextStyle(
  color: wine,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.75,
  fontSize: 24,
);

String travelDates(Map<String, dynamic> trip) {
  const months = [
    'stycznia',
    'lutego',
    'marca',
    'kwietnia',
    'maja',
    'czerwca',
    'lipca',
    'sierpnia',
    'września',
    'października',
    'listopada',
    'grudnia',
  ];
  final a = DateTime.parse(trip['start_date'] as String);
  final b = DateTime.parse(trip['end_date'] as String);
  String full(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
  if (a == b) return full(a);
  if (a.year != b.year) return '${full(a)} – ${full(b)}';
  if (a.month != b.month) return '${a.day} ${months[a.month - 1]} – ${full(b)}';
  return '${a.day}–${full(b)}';
}

class TravelCard extends StatelessWidget {
  final Map<String, dynamic> trip;
  final VoidCallback open;
  final Widget? menu;
  const TravelCard({
    super.key,
    required this.trip,
    required this.open,
    this.menu,
  });
  @override
  Widget build(BuildContext context) {
    final past = DateTime.parse(
      trip['end_date'] as String,
    ).isBefore(DateUtils.dateOnly(DateTime.now()));
    final title = trip['title'].toString();
    final destination = trip['destination'].toString();
    final started = !DateTime.parse(
      trip['start_date'] as String,
    ).isAfter(DateUtils.dateOnly(DateTime.now()));
    final status = past
        ? 'Zakończona'
        : started
        ? 'W trakcie'
        : 'Nadchodząca';
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    past
                        ? Icons.check_circle_outline
                        : Icons.flight_takeoff_rounded,
                    color: past ? Colors.black54 : coral,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status,
                      style: TextStyle(
                        color: past ? Colors.black54 : const Color(0xffaa4032),
                      ),
                    ),
                  ),
                  menu ??
                      const SizedBox(
                        height: 44,
                        child: Icon(Icons.chevron_right, color: Colors.black45),
                      ),
                ],
              ),
              Text(title, style: heading),
              if (destination.toLowerCase() != title.toLowerCase())
                Text(destination),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: Colors.black54,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      travelDates(trip),
                      style: const TextStyle(color: Color(0xA6000000)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
