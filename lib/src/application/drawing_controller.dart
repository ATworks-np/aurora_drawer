import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../domain/models.dart';
import '../data/gemini_service.dart';

class DrawingController extends ChangeNotifier {
  DrawingController();

  // Layers state
  final List<Layer> _layers = [];
  UnmodifiableListView<Layer> get layers => UnmodifiableListView(_layers);
  int _activeLayerIndex = 0;
  int get activeLayerIndex => _activeLayerIndex;
  int _layerCounter = 1;

  // Tool and history state
  Tool _tool = Tool.pen;
  Tool get tool => _tool;
  double penWidth = 3.0;
  double penOpacity = 1.0; // 0.0 (transparent) - 1.0 (opaque)
  double eraserWidth = 24.0;
  final List<HistoryEntry> _undoStack = [];
  final List<HistoryEntry> _redoStack = [];
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  // AI Agent tab state
  int? activeAgentStep; // null = show steps list; 1-5 = show chat for that step
  final Map<int, List<ChatMessage>> agentChats = {}; // step -> messages

  // Step1: Getting started state
  bool step1Started = false;
  final List<String> step1ImagePaths = [
    'lib/assets/images/illustrations/step1/1.png',
    'lib/assets/images/illustrations/step1/2.png',
  ];
  String? step1SelectedImagePath;
  bool step1Generating = false;
  Uint8List? step1GeneratedImage;

  void init() {
    _ensureAtLeastOneLayer();
  }

  // Step1: trigger loading UI
  void startStep1() {
    if (!step1Started) {
      step1Started = true;
      // ensure chat list for step 1 exists
      agentChats.putIfAbsent(1, () => []);
      notifyListeners();
    }
  }

  void _ensureAtLeastOneLayer() {
    if (_layers.isEmpty) {
      _layers.add(Layer(name: 'Layer $_layerCounter'));
      _activeLayerIndex = 0;
      _layerCounter++;
    }
  }

  void addLayer() {
    _layers.insert(0, Layer(name: 'Layer $_layerCounter'));
    _activeLayerIndex = 0;
    _layerCounter++;
    notifyListeners();
  }

  void deleteActiveLayer() {
    if (_layers.isEmpty) return;
    _layers.removeAt(_activeLayerIndex);
    if (_layers.isEmpty) {
      _ensureAtLeastOneLayer();
    } else {
      _activeLayerIndex = _activeLayerIndex.clamp(0, _layers.length - 1);
    }
    notifyListeners();
  }

  void toggleVisibility(int index) {
    _layers[index] = _layers[index].copyWith(visible: !_layers[index].visible);
    notifyListeners();
  }

  // Set opacity for a given layer (0.0 - 1.0)
  void setLayerOpacity(int index, double value) {
    if (index < 0 || index >= _layers.length) return;
    _layers[index] = _layers[index].copyWith(opacity: value.clamp(0.0, 1.0));
    notifyListeners();
  }

  void setActiveLayerOpacity(double value) {
    setLayerOpacity(_activeLayerIndex, value);
  }

  void selectLayer(int index) {
    _activeLayerIndex = index;
    notifyListeners();
  }

  void reorderLayers(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _layers.removeAt(oldIndex);
    _layers.insert(newIndex, item);
    if (_activeLayerIndex == oldIndex) {
      _activeLayerIndex = newIndex;
    } else if (oldIndex < _activeLayerIndex && newIndex >= _activeLayerIndex) {
      _activeLayerIndex -= 1;
    } else if (oldIndex > _activeLayerIndex && newIndex <= _activeLayerIndex) {
      _activeLayerIndex += 1;
    }
    notifyListeners();
  }

  void startStroke(ui.Offset pos, {double? pressure, double? pressureMin, double? pressureMax, ui.PointerDeviceKind? kind}) {
    final layer = _layers[_activeLayerIndex];
    if (layer.isAi) return; // AI layers are not editable

    // Normalize pressure (0..1). Use defaults if not provided or invalid.
    double t = 1.0;
    if (_tool == Tool.pen) {
      final pMin = (pressureMin ?? 0.0);
      final pMax = (pressureMax ?? 1.0);
      final p = pressure ?? 1.0;
      final denom = (pMax - pMin).abs();
      if (denom > 1e-6) {
        t = ((p - pMin) / denom).clamp(0.0, 1.0);
      } else {
        t = p.clamp(0.0, 1.0);
      }
    }

    // Map pressure to width and opacity multipliers ("nice" feeling curve)
    // Width: 0.4x at light pressure -> 2.5x at max
    final widthMultiplier = 0.4 + (2.5 - 0.4) * t;
    // Opacity: 0.2x at light -> 1.0x at max
    final opacityMultiplier = 0.2 + (1.0 - 0.2) * t;

    final effectiveWidth = _tool == Tool.pen ? (penWidth * widthMultiplier) : eraserWidth;
    final effectiveOpacity = (_tool == Tool.pen ? (penOpacity * opacityMultiplier) : 0.0).clamp(0.0, 1.0);

    final paint = ui.Paint()
      ..color = _tool == Tool.pen
          ? ui.Color.fromARGB((effectiveOpacity * 255).round(), 0, 0, 0)
          : const ui.Color(0x00000000)
      ..strokeWidth = effectiveWidth
      ..style = ui.PaintingStyle.stroke
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..blendMode = _tool == Tool.pen ? ui.BlendMode.srcOver : ui.BlendMode.clear
      ..isAntiAlias = true;

    layer.strokes.add(Stroke(
      points: [pos],
      paint: paint,
    ));
    notifyListeners();
  }

  void addPoint(ui.Offset pos) {
    final layer = _layers[_activeLayerIndex];
    if (layer.isAi) return; // AI layers are not editable
    if (layer.strokes.isEmpty) return;
    layer.strokes.last.points.add(pos);
    notifyListeners();
  }

  void endStroke() {
    if (_layers.isEmpty) return;
    final layer = _layers[_activeLayerIndex];
    if (layer.isAi) return; // AI layers are not editable
    if (layer.strokes.isEmpty) return;
    final stroke = layer.strokes.last;
    if (stroke.points.isNotEmpty) {
      _undoStack.add(HistoryEntry(layerId: _layers[_activeLayerIndex].id, stroke: stroke));
      _redoStack.clear();
    }
    notifyListeners();
  }

  int _findLayerIndexById(String id) {
    return _layers.indexWhere((l) => l.id == id);
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    final entry = _undoStack.removeLast();
    final idx = _findLayerIndexById(entry.layerId);
    if (idx == -1) return;
    _layers[idx].strokes.remove(entry.stroke);
    _redoStack.add(entry);
    notifyListeners();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    final entry = _redoStack.removeLast();
    final idx = _findLayerIndexById(entry.layerId);
    if (idx == -1) return;
    _layers[idx].strokes.add(entry.stroke);
    _undoStack.add(entry);
    notifyListeners();
  }

  void toggleTool() {
    _tool = _tool == Tool.pen ? Tool.eraser : Tool.pen;
    notifyListeners();
  }

  void setPenWidth(double value) {
    penWidth = value.clamp(0.5, 64.0);
    notifyListeners();
  }

  void setPenOpacity(double value) {
    penOpacity = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  // Adds an AI image layer (visibility-only) from raw bytes
  // Requirement: AI layer should be added at the bottom (back-most)
  Future<void> addAiLayer(Uint8List imageBytes) async {
    try {
      final codec = await ui.instantiateImageCodec(imageBytes);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      // Append to the end to make it the bottom-most layer
      _layers.add(Layer(name: 'AI Layer', isAi: true, image: img));
      _activeLayerIndex = _layers.length - 1; // focus the newly added AI layer
      notifyListeners();
    } catch (_) {
      // ignore decode errors
    }
  }

  // AI Chat helpers
  void openAgentStep(int step) {
    activeAgentStep = step;
    agentChats.putIfAbsent(step, () => []);
    notifyListeners();
  }

  void closeAgentStep() {
    activeAgentStep = null;
    notifyListeners();
  }

  void sendAgentMessage(String text) {
    final step = activeAgentStep;
    if (step == null) return;
    final msgs = List<ChatMessage>.of(agentChats[step] ?? []);
    msgs.add(ChatMessage(role: ChatRole.user, text: text));
    agentChats[step] = msgs;
    notifyListeners();

    // placeholder agent reply
    final reply = List<ChatMessage>.of(agentChats[step]!);
    reply.add(ChatMessage(role: ChatRole.agent, text: 'AI Agentは現在準備中です。'));
    agentChats[step] = reply;
    notifyListeners();
  }

  Future<void> selectStep1Image(String path) async {
    // Record selection and show agent message
    step1SelectedImagePath = path;
    step1GeneratedImage = null;
    step1Generating = true;

    // Append the required agent message to Step 1 chat
    final msgs = List<ChatMessage>.of(agentChats[1] ?? []);
    msgs.add(ChatMessage(role: ChatRole.agent, text: 'わかりました！それでは下絵を生成します。'));
    agentChats[1] = msgs;
    notifyListeners();

    try {
      // Load only the selected image bytes (prompt is no longer loaded from assets)
      final String prompt = '';
      final imgData = await rootBundle.load(path);
      final imgBytes = imgData.buffer.asUint8List();

      // Call Gemini service; fallback to input image if service not configured/failed
      final generated = await GeminiService.imageToLineart(
        imageBytes: imgBytes,
        prompt: prompt,
        mimeType: path.toLowerCase().endsWith('.jpg') || path.toLowerCase().endsWith('.jpeg')
            ? 'image/jpeg'
            : 'image/png',
      );

      step1GeneratedImage = generated;
    } catch (_) {
      // On any error, keep generated null and rely on fallback behavior
    } finally {
      step1Generating = false;
      notifyListeners();
    }
  }
}
