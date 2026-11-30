class GraphEdge {
  final String target;
  final double weight;

  const GraphEdge({required this.target, required this.weight});
}

class WeightedGraph {
  final Map<String, List<GraphEdge>> _adjacencyList = {};

  Set<String> get vertices => _adjacencyList.keys.toSet();

  void addVertex(String id) {
    _adjacencyList.putIfAbsent(id, () => []);
  }

  bool containsVertex(String id) {
    return _adjacencyList.containsKey(id);
  }

  void addEdge({
    required String from,
    required String to,
    required double weight,
    bool bidirectional = true,
  }) {
    if (!weight.isFinite || weight < 0) {
      throw ArgumentError('Waga krawedzi musi byc skonczona i nieujemna.');
    }

    addVertex(from);
    addVertex(to);

    _adjacencyList[from]!.add(GraphEdge(target: to, weight: weight));

    if (bidirectional) {
      _adjacencyList[to]!.add(GraphEdge(target: from, weight: weight));
    }
  }

  List<GraphEdge> neighbors(String vertex) {
    return List<GraphEdge>.unmodifiable(_adjacencyList[vertex] ?? []);
  }
}
