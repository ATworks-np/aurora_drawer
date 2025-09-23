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
  Layer({required this.name, bool? visible, this.isAi = false, this.image, double? opacity})
      : visible = visible ?? true,
        opacity = (opacity ?? 1.0).clamp(0.0, 1.0),
        id = _nextId();

  final String id;
  final String name;
  final List<Stroke> strokes = [];
  final bool visible;

  // AI layer properties
  final bool isAi; // if true, this layer is an AI image layer (non-editable, visibility only)
  final Image? image; // decoded image to paint

  // Opacity (0.0 - 1.0). Used especially for AI image layers.
  final double opacity;

  Layer copyWith({String? name, bool? visible, bool? isAi, Image? image, double? opacity}) {
    final copy = Layer(
      name: name ?? this.name,
      visible: visible ?? this.visible,
      isAi: isAi ?? this.isAi,
      image: image ?? this.image,
      opacity: opacity ?? this.opacity,
    );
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
