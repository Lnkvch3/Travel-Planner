import 'dart:math' as math;

import 'weighted_graph.dart';

class RoadNode {
  final String id;
  final double latitude;
  final double longitude;

  const RoadNode({
    required this.id,
    required this.latitude,
    required this.longitude,
  });
}

class RoadGraph extends WeightedGraph {
  final Map<String, RoadNode> _nodes = {};

  Map<String, RoadNode> get nodes => Map<String, RoadNode>.unmodifiable(_nodes);

  void addNode(RoadNode node) {
    if (!node.latitude.isFinite ||
        !node.longitude.isFinite ||
        node.latitude.abs() > 90 ||
        node.longitude.abs() > 180) {
      throw ArgumentError('Niepoprawne wspolrzedne GPS.');
    }

    final existing = _nodes[node.id];

    if (existing != null &&
        (existing.latitude != node.latitude ||
            existing.longitude != node.longitude)) {
      throw ArgumentError('Wierzcholek ma juz inne wspolrzedne.');
    }

    _nodes[node.id] = node;
    addVertex(node.id);
  }

  RoadNode getNode(String id) {
    final node = _nodes[id];

    if (node == null) {
      throw ArgumentError('Nie znaleziono punktu: $id');
    }

    return node;
  }

  // Odleglosc geograficzna w metrach.
  static double distanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0;

    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;

    final latitude1 = lat1 * math.pi / 180;
    final latitude2 = lat2 * math.pi / 180;

    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(latitude1) *
            math.cos(latitude2) *
            math.pow(math.sin(dLon / 2), 2);

    final safeA = a.clamp(0.0, 1.0).toDouble();

    final c = 2 * math.atan2(math.sqrt(safeA), math.sqrt(1 - safeA));

    return earthRadius * c;
  }

  // Odleglosc pomiedzy dwoma wezlami grafu.
  double distanceBetween(String from, String to) {
    final first = getNode(from);
    final second = getNode(to);

    return distanceMeters(
      first.latitude,
      first.longitude,
      second.latitude,
      second.longitude,
    );
  }

  // Dodawanie odcinka drogi.
  void addRoad({
    required String from,
    required String to,
    bool bidirectional = true,
  }) {
    addEdge(
      from: from,
      to: to,
      weight: distanceBetween(from, to),
      bidirectional: bidirectional,
    );
  }

  // Heurystyka dla algorytmu A*.
  double heuristic(String vertex, String goal) {
    return distanceBetween(vertex, goal);
  }

  // Wyszukiwanie najblizszego wezla sieci drog.
  RoadNode? findNearestNode({
    required double latitude,
    required double longitude,
  }) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw ArgumentError('Niepoprawne wspolrzedne GPS.');
    }

    RoadNode? nearest;
    double smallestDistance = double.infinity;

    for (final node in _nodes.values) {
      final distance = distanceMeters(
        latitude,
        longitude,
        node.latitude,
        node.longitude,
      );

      if (distance < smallestDistance) {
        smallestDistance = distance;
        nearest = node;
      }
    }

    return nearest;
  }
}
