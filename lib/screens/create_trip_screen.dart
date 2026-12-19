import 'package:flutter/material.dart';
import '../services/api_service.dart';

class CreateTripScreen extends StatefulWidget {
  final Map<String, dynamic>? trip;
  const CreateTripScreen({super.key, this.trip});

  @override
  State<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends State<CreateTripScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final destination = TextEditingController();
  final description = TextEditingController();
  DateTimeRange? dates;
  bool saving = false;
  bool get editing => widget.trip != null;

  @override
  void initState() {
    super.initState();
    final trip = widget.trip;
    if (trip == null) return;
    title.text = trip['title'] as String;
    destination.text = trip['destination'] as String;
    description.text = trip['description'] as String? ?? '';
    dates = DateTimeRange(
      start: DateTime.parse(trip['start_date'] as String),
      end: DateTime.parse(trip['end_date'] as String),
    );
  }

  @override
  void dispose() {
    title.dispose();
    destination.dispose();
    description.dispose();
    super.dispose();
  }

  String iso(DateTime d) => d.toIso8601String().split('T').first;
  String display(DateTime d) => iso(d).split('-').reversed.join('.');

  Future<void> selectDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = dates?.start ?? today;
    final end = dates?.end ?? today;
    final upper = DateTime(today.year + 15, 12, 31);
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: dates,
      firstDate: start.isBefore(today) ? start : today,
      lastDate: end.isAfter(upper) ? end : upper,
    );
    if (mounted && range != null) setState(() => dates = range);
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    final range = dates;
    if (range == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Wybierz daty podróży')));
      return;
    }
    setState(() => saving = true);
    try {
      final trip = widget.trip;
      if (trip == null) {
        await ApiService.createTrip(
          title: title.text.trim(),
          destination: destination.text.trim(),
          description: description.text.trim(),
          startDate: iso(range.start),
          endDate: iso(range.end),
        );
      } else {
        await ApiService.updateTrip(
          tripId: trip['id'] as int,
          title: title.text.trim(),
          destination: destination.text.trim(),
          description: description.text.trim(),
          startDate: iso(range.start),
          endDate: iso(range.end),
        );
      }
      if (!mounted) return;
      setState(() => saving = false);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = dates;
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: Text(editing ? 'Edytuj podróż' : 'Nowa podróż')),
        body: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                editing ? 'Dane podróży' : 'Zaplanuj nową podróż',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: title,
                enabled: !saving,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Nazwa podróży',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Podaj nazwę podróży' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: destination,
                enabled: !saving,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Dokąd jedziesz?',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Podaj miejsce docelowe' : null,
              ),
              OutlinedButton.icon(
                onPressed: saving ? null : selectDates,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  range == null
                      ? 'Wybierz daty podróży'
                      : '${display(range.start)} – ${display(range.end)}',
                ),
              ),
              if (editing)
                const Text(
                  'Termin musi obejmować wszystkie zapisane atrakcje i plany dnia.',
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: description,
                enabled: !saving,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Opis (opcjonalnie)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: saving ? null : save,
                icon: Icon(editing ? Icons.save_outlined : Icons.add),
                label: Text(
                  saving
                      ? 'Zapisywanie...'
                      : editing
                      ? 'Zapisz zmiany'
                      : 'Utwórz podróż',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
