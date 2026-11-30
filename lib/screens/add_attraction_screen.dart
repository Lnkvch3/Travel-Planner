import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'attractions_map_screen.dart';

class AddAttractionScreen extends StatefulWidget {
  final int tripId;
  final DateTime visitDate;

  const AddAttractionScreen({
    super.key,
    required this.tripId,
    required this.visitDate,
  });

  @override
  State<AddAttractionScreen> createState() => _AddAttractionScreenState();
}

class _AddAttractionScreenState extends State<AddAttractionScreen> {
  final searchController = TextEditingController();
  final cityController = TextEditingController();
  final catalogSearchController = TextEditingController();
  String catalogQuery = '';
  bool hideUnnamed = true;
  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final latitudeController = TextEditingController();
  final longitudeController = TextEditingController();

  int mode = 0; // 0: wyszukiwanie, 1: odkrywanie, 2: ręcznie
  bool isSearching = false;
  bool isSaving = false;
  bool isDiscovering = false;
  bool isLoadingDetails = false;
  bool isFindingCity = false;
  String category = 'wszystkie';
  Map<String, dynamic>? selectedCity;
  List<Map<String, dynamic>> searchResults = [];
  List<Map<String, dynamic>> discoveryResults = [];

  static const categories = <String, String>{
    'wszystkie': 'Wszystkie atrakcje',
    'zabytki': 'Zabytki',
    'muzea': 'Muzea',
    'parki': 'Parki',
    'punkty_widokowe': 'Punkty widokowe',
    'gastronomia': 'Gastronomia',
  };

  String get visitDate {
    final date = widget.visitDate;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> searchPlaces() async {
    final query = searchController.text.trim();
    if (query.length < 3) {
      showMessage('Wpisz co najmniej 3 znaki');
      return;
    }
    setState(() {
      isSearching = true;
      searchResults = [];
    });
    try {
      final results = await ApiService.searchPlaces(query);
      if (!mounted) return;
      setState(() => searchResults = results);
      if (results.isEmpty) showMessage('Nie znaleziono miejsc');
    } catch (e) {
      if (mounted) showMessage('Błąd wyszukiwania: $e');
    } finally {
      if (mounted) setState(() => isSearching = false);
    }
  }

  void selectPlace(Map<String, dynamic> place) {
    final latitude = double.tryParse(place['lat'].toString());
    final longitude = double.tryParse(place['lon'].toString());
    if (latitude == null || longitude == null) {
      showMessage('To miejsce nie ma poprawnych współrzędnych');
      return;
    }
    setState(() {
      nameController.text = place['name']?.toString() ?? '';
      descriptionController.text = place['display_name']?.toString() ?? '';
      latitudeController.text = latitude.toString();
      longitudeController.text = longitude.toString();
      mode = 2;
    });
    showMessage('Wybrano miejsce. Możesz je teraz zapisać.');
  }

  Future<void> findCity() async {
    final query = cityController.text.trim();
    if (query.length < 3) {
      showMessage('Wpisz nazwę miasta (co najmniej 3 znaki)');
      return;
    }
    setState(() {
      isFindingCity = true;
      selectedCity = null;
      discoveryResults = [];
    });
    try {
      final results = await ApiService.searchPlaces(query);
      if (!mounted) return;
      if (results.isEmpty) {
        showMessage('Nie znaleziono lokalizacji');
        return;
      }
      // Wybór miasta z listy zapobiega użyciu przypadkowej pierwszej lokalizacji.
      final chosen = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Wybierz lokalizację')),
              ...results
                  .take(10)
                  .map(
                    (place) => ListTile(
                      leading: const Icon(Icons.location_city),
                      title: Text(
                        place['display_name']?.toString() ??
                            place['name']?.toString() ??
                            'Lokalizacja',
                      ),
                      onTap: () => Navigator.pop(sheetContext, place),
                    ),
                  ),
            ],
          ),
        ),
      );
      if (!mounted || chosen == null) return;
      final lat = double.tryParse(chosen['lat'].toString());
      final lon = double.tryParse(chosen['lon'].toString());
      if (lat == null || lon == null) {
        showMessage('Brak współrzędnych wybranej lokalizacji');
        return;
      }
      setState(() => selectedCity = chosen);
      await discoverPlaces();
    } catch (e) {
      if (mounted) showMessage('Nie udało się znaleźć miasta: $e');
    } finally {
      if (mounted) setState(() => isFindingCity = false);
    }
  }

  List<Map<String, dynamic>> get filteredAttractions {
    final query = catalogQuery.trim().toLowerCase();

    return discoveryResults.where((place) {
      final name = place['name']?.toString().trim() ?? '';

      if (hideUnnamed && (name.isEmpty || name == 'Obiekt bez nazwy')) {
        return false;
      }

      return query.isEmpty || name.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> openAttractionsMap() async {
    final city = selectedCity;

    if (city == null || discoveryResults.isEmpty) {
      showMessage('Najpierw pobierz atrakcje');
      return;
    }

    final lat = double.tryParse(city['lat'].toString());
    final lon = double.tryParse(city['lon'].toString());

    if (lat == null || lon == null) return;

    final selected = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => AttractionsMapScreen(
          attractions: filteredAttractions,
          latitude: lat,
          longitude: lon,
        ),
      ),
    );

    if (!mounted || selected == null) return;

    await showDiscoveryDetails(selected);
  }

  Future<void> discoverPlaces() async {
    final city = selectedCity;
    if (city == null) {
      showMessage('Najpierw wybierz miasto');
      return;
    }
    final lat = double.tryParse(city['lat'].toString());
    final lon = double.tryParse(city['lon'].toString());
    if (lat == null || lon == null) return;
    setState(() {
      isDiscovering = true;
      discoveryResults = [];
    });
    try {
      final results = await ApiService.discoverPlaces(
        latitude: lat,
        longitude: lon,
        category: category,
        radius: 10000,
      );
      if (!mounted) return;
      setState(() => discoveryResults = results);
      if (results.isEmpty) {
        showMessage('Brak wyników. Spróbuj innej kategorii lub lokalizacji.');
      }
    } catch (e) {
      if (mounted) showMessage('Błąd pobierania katalogu: $e');
    } finally {
      if (mounted) setState(() => isDiscovering = false);
    }
  }

  Future<void> showDiscoveryDetails(Map<String, dynamic> place) async {
    if (isLoadingDetails) return;

    setState(() => isLoadingDetails = true);

    final xid = place['xid']?.toString();

    Map<String, dynamic>? details;

    if (xid != null && xid.isNotEmpty) {
      try {
        details = await ApiService.getOpenTripMapDetails(xid);
      } catch (e) {
        if (mounted) {
          showMessage('Nie udało się pobrać szczegółów: $e');
        }
      }
    }

    if (!mounted) return;

    setState(() => isLoadingDetails = false);

    final name = place['name']?.toString() ?? 'Atrakcja';
    final extract = details?['extract']?.toString();
    final description = (extract != null && extract.isNotEmpty)
        ? extract
        : 'Brak dostępnego opisu dla tej atrakcji.';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.82,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 14),
              Text(name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(description),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: isSaving
                    ? null
                    : () async {
                        Navigator.pop(sheetContext);
                        await saveDiscoveredAttraction(place, extract);
                      },
                icon: const Icon(Icons.add),
                label: const Text('Dodaj do planu dnia'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Źrodło danych: OpenTripMap, OpenStreetMap i Wikipedia.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> saveDiscoveredAttraction(
    Map<String, dynamic> place,
    String? extract,
  ) async {
    final latitude = (place['latitude'] as num?)?.toDouble();
    final longitude = (place['longitude'] as num?)?.toDouble();
    if (latitude == null || longitude == null) {
      showMessage('Atrakcja nie ma poprawnych współrzędnych');
      return;
    }
    setState(() => isSaving = true);
    try {
      await ApiService.addAttraction(
        tripId: widget.tripId,
        name: place['name']?.toString() ?? 'Atrakcja',
        description: extract ?? '',
        latitude: latitude,
        longitude: longitude,
        visitDate: visitDate,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage('Nie udało się dodać atrakcji: $e');
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Future<void> saveAttraction() async {
    final name = nameController.text.trim();
    final latText = latitudeController.text.trim();
    final lonText = longitudeController.text.trim();
    if (name.isEmpty) {
      showMessage('Podaj nazwę atrakcji');
      return;
    }
    final latitude = latText.isEmpty
        ? null
        : double.tryParse(latText.replaceAll(',', '.'));
    final longitude = lonText.isEmpty
        ? null
        : double.tryParse(lonText.replaceAll(',', '.'));
    if ((latText.isNotEmpty && latitude == null) ||
        (lonText.isNotEmpty && longitude == null) ||
        (latitude == null) != (longitude == null) ||
        (latitude != null && (latitude < -90 || latitude > 90)) ||
        (longitude != null && (longitude < -180 || longitude > 180))) {
      showMessage('Podaj poprawne współrzędne GPS lub zostaw oba pola puste');
      return;
    }
    setState(() => isSaving = true);
    try {
      await ApiService.addAttraction(
        tripId: widget.tripId,
        name: name,
        description: descriptionController.text.trim(),
        latitude: latitude,
        longitude: longitude,
        visitDate: visitDate,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage('Nie udało się zapisać atrakcji: $e');
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    cityController.dispose();
    nameController.dispose();
    descriptionController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
    super.dispose();
    catalogSearchController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dodaj atrakcję')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Data zwiedzania: $visitDate',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.search),
                label: Text('Szukaj'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.explore),
                label: Text('Odkrywaj'),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.edit_location_alt),
                label: Text('Własna'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) =>
                setState(() => mode = selection.first),
          ),
          const SizedBox(height: 20),
          if (mode == 0) ...[
            TextField(
              controller: searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                if (!isSearching) searchPlaces();
              },
              decoration: const InputDecoration(
                labelText: 'Wyszukaj miejsce na świecie',
                hintText: 'Np. Colosseum Rome',
                prefixIcon: Icon(Icons.travel_explore),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isSearching ? null : searchPlaces,
              icon: isSearching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(isSearching ? 'Wyszukiwanie...' : 'Wyszukaj'),
            ),
            const SizedBox(height: 12),
            ...searchResults.map(
              (place) => Card(
                child: ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(place['name']?.toString() ?? ''),
                  subtitle: Text(
                    place['display_name']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.add_circle_outline),
                  onTap: () => selectPlace(place),
                ),
              ),
            ),
          ] else if (mode == 1) ...[
            TextField(
              controller: cityController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                if (!isFindingCity) findCity();
              },
              decoration: const InputDecoration(
                labelText: 'Miasto lub lokalizacja',
                hintText: 'Np. Roma, Italia',
                prefixIcon: Icon(Icons.location_city),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isFindingCity ? null : findCity,
              icon: const Icon(Icons.location_searching),
              label: Text(
                isFindingCity
                    ? 'Wyszukiwanie miasta...'
                    : 'Wybierz lokalizację',
              ),
            ),
            if (selectedCity != null) ...[
              const SizedBox(height: 10),
              Text(
                'Wybrano: ${selectedCity!['display_name'] ?? selectedCity!['name'] ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: const InputDecoration(
                labelText: 'Kategoria',
                border: OutlineInputBorder(),
              ),
              items: categories.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => category = value);
                if (selectedCity != null) discoverPlaces();
              },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: (isDiscovering || selectedCity == null)
                  ? null
                  : discoverPlaces,
              icon: const Icon(Icons.explore),
              label: const Text('Pokaż atrakcje'),
            ),
            if (isDiscovering) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 8),
              const Center(
                child: Text('Pobieranie atrakcji może chwilę potrwać...'),
              ),
            ],
            const SizedBox(height: 12),
            if (discoveryResults.isNotEmpty) ...[
              TextField(
                controller: catalogSearchController,
                onChanged: (value) {
                  setState(() => catalogQuery = value);
                },
                decoration: InputDecoration(
                  labelText: 'Szukaj w katalogu atrakcji',
                  hintText: 'Np. Bridge Tower',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      catalogSearchController.clear();
                      setState(() => catalogQuery = '');
                    },
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ukryj obiekty bez nazwy'),
                value: hideUnnamed,
                onChanged: (value) {
                  setState(() => hideUnnamed = value);
                },
              ),
              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: openAttractionsMap,
                icon: const Icon(Icons.map_outlined),
                label: const Text('Pokaż na mapie'),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Wyświetlono ${filteredAttractions.length} '
                  'z ${discoveryResults.length} obiektów',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],

            ...filteredAttractions.map((place) {
              final name = place['name']?.toString() ?? 'Atrakcja';
              final image = place['image']?.toString();
              final hasImage = image != null && image.isNotEmpty;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: hasImage
                          ? Image.network(
                              image,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(
                                  Icons.image_not_supported_outlined,
                                );
                              },
                            )
                          : Container(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              child: const Icon(Icons.place_outlined),
                            ),
                    ),
                  ),
                  title: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(categories[category] ?? category),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: isSaving ? null : () => showDiscoveryDetails(place),
                ),
              );
            }),
          ] else ...[
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Nazwa atrakcji',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Opis (opcjonalnie)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: latitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Szerokość geograficzna',
                hintText: 'np. 41.8902',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: longitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Długość geograficzna',
                hintText: 'np. 12.4922',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: isSaving ? null : saveAttraction,
              icon: const Icon(Icons.save_outlined),
              label: Text(isSaving ? 'Zapisywanie...' : 'Zapisz atrakcję'),
            ),
          ],
        ],
      ),
    );
  }
}
