import 'dart:ui';

int _layerSeq = 0;
String _nextId() => 'layer_${DateTime.now().microsecondsSinceEpoch}_${_layerSeq++}';

// Drawing tool types
enum Tool { pen, eraser }

// History entry for undo/redo. Stores layer id and the stroke instance.
class HistoryEntry {
  HistoryEntry({required this.layerId, required this.stroke});
  final String layerId;
  final Stroke stroke;
}

// Simple chat models for AI Agent tab
enum ChatRole { user, agent }

class ChatMessage {
  ChatMessage({required this.role, required this.text});
  final ChatRole role;
  final String text;
}

class Layer {
  Layer({required this.name, bool? visible})
      : visible = visible ?? true,
        id = _nextId();

  final String id;
  final String name;
  final List<Stroke> strokes = [];
  final bool visible;

  Layer copyWith({String? name, bool? visible}) {
    final copy = Layer(name: name ?? this.name, visible: visible ?? this.visible);
    copy.strokes.addAll(strokes.map((s) => s.copy()));
    return copy;
  }
}

class Stroke {
  Stroke({required this.points, required this.paint});
  final List<Offset> points;
  final Paint paint;

  Stroke copy() => Stroke(points: List.of(points), paint: paint..isAntiAlias);
}
