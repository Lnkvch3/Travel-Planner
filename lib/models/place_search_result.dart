class PlaceSearchResult {
  final String name;
  final String displayName;
  final double latitude;
  final double longitude;

  const PlaceSearchResult({
    required this.name,
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  factory PlaceSearchResult.fromJson(Map<String, dynamic> json) {
    final displayName = json['display_name'] as String? ?? '';

    return PlaceSearchResult(
      name: json['name']?.toString().isNotEmpty == true
          ? json['name'].toString()
          : displayName.split(',').first.trim(),
      displayName: displayName,
      latitude: double.parse(json['lat'].toString()),
      longitude: double.parse(json['lon'].toString()),
    );
  }
}
