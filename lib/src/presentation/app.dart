import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' as rendering hide Layer;

import '../application/drawing_controller.dart';
import '../domain/models.dart';
import '../data/image_saver.dart';

class AuroraDrawerApp extends StatelessWidget {
  const AuroraDrawerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aurora Drawer',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF6F00),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const DrawingHomePage(),
    );
  }
}

class DrawingHomePage extends StatefulWidget {
  const DrawingHomePage({super.key});

  @override
  State<DrawingHomePage> createState() => _DrawingHomePageState();
}

class _DrawingHomePageState extends State<DrawingHomePage> {
  // Aurora gradients
  LinearGradient get _auroraGradient => const LinearGradient(
        colors: [
          Color(0xFF1A0911), // deep night burgundy
          Color(0xFF8E24AA), // red-purple
          Color(0xFFFF6F00), // vibrant orange
          Color(0xFFFFD54F), // warm yellow
        ],
        stops: [0.0, 0.35, 0.7, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  LinearGradient get _sidebarGradient => const LinearGradient(
        colors: [
          Color(0xCC1A0911),
          Color(0xCC3A0F1E),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  final GlobalKey _canvasKey = GlobalKey();
  late final DrawingController _controller;
  final TextEditingController _chatController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = DrawingController()..init();
  }

  @override
  void dispose() {
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _saveImage() async {
    try {
      final boundary = _canvasKey.currentContext?.findRenderObject() as rendering.RenderRepaintBoundary?;
      if (boundary == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存に失敗しました: キャプチャできませんでした')),
        );
        return;
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存に失敗しました: 画像変換エラー')),
        );
        return;
      }
      final bytes = byteData.buffer.asUint8List();
      final result = await ImageSaver.savePng(bytes);
      if (!mounted) return;
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存しました: ${result.filePath}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存に失敗しました: ${result.error}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存に失敗しました: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Aurora Drawer - Layers Demo'),
            flexibleSpace: Container(
              decoration: BoxDecoration(gradient: _auroraGradient),
            ),
            actions: [
              IconButton(
                tooltip: 'Undo',
                onPressed: _controller.canUndo ? _controller.undo : null,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: _controller.canRedo ? _controller.redo : null,
                icon: const Icon(Icons.redo),
              ),
              IconButton(
                tooltip: '画像を保存',
                onPressed: _saveImage,
                icon: const Icon(Icons.save_alt),
              ),
              IconButton(
                tooltip: _controller.tool == Tool.eraser ? 'Switch to Pen' : 'Switch to Eraser',
                onPressed: _controller.toggleTool,
                icon: Icon(_controller.tool == Tool.eraser ? Icons.brush_outlined : Icons.cleaning_services_outlined),
              ),
              IconButton(
                tooltip: 'Add Layer',
                onPressed: _controller.addLayer,
                icon: const Icon(Icons.layers_outlined),
              ),
              IconButton(
                tooltip: 'Delete Active Layer',
                onPressed: _controller.layers.isNotEmpty && _controller.layers[_controller.activeLayerIndex].isAi
                    ? null
                    : _controller.deleteActiveLayer,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          body: Row(
            children: [
              // Drawing area
              Expanded(
                child: Listener(
                  onPointerDown: (e) => _controller.startStroke(
                    e.localPosition,
                    pressure: e.pressure,
                    pressureMin: e.pressureMin,
                    pressureMax: e.pressureMax,
                    kind: e.kind,
                  ),
                  onPointerMove: (e) => _controller.addPoint(e.localPosition),
                  onPointerUp: (e) => _controller.endStroke(),
                  child: RepaintBoundary(
                    key: _canvasKey,
                    child: Container(
                      color: const Color(0xFFF8F8F8),
                      child: CustomPaint(
                        painter: LayersPainter(_controller.layers),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),

              // Right sidebar for layers
              Container(
                width: 260,
                decoration: BoxDecoration(
                  gradient: _sidebarGradient,
                  border: Border(left: BorderSide(color: Theme.of(context).dividerColor)),
                ),
                child: DefaultTabController(
                  length: 2,
                  child: Column(
                    children: [
                      const TabBar(
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white70,
                        indicatorColor: Colors.white,
                        tabs: [
                          Tab(text: 'Layers'),
                          Tab(text: 'AI Agent'),
                        ],
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: TabBarView(
                          children: [
                            // Layers tab
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  child: Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'Layers',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Add Layer',
                                        onPressed: _controller.addLayer,
                                        icon: const Icon(Icons.add),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete Active Layer',
                                        onPressed: _controller.layers.isNotEmpty && _controller.layers[_controller.activeLayerIndex].isAi
                                            ? null
                                            : _controller.deleteActiveLayer,
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1),
                                // Pen settings (when pen tool is active and editing layer)
                                if (_controller.tool == Tool.pen &&
                                    _controller.layers.isNotEmpty &&
                                    !_controller.layers[_controller.activeLayerIndex].isAi)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('ペン設定', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 8),
                                        // Thickness
                                        Row(
                                          children: [
                                            const Icon(Icons.brush, size: 16),
                                            const SizedBox(width: 8),
                                            const Text('太さ', style: TextStyle(fontSize: 12)),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Slider(
                                                min: 0.5,
                                                max: 64.0,
                                                divisions: 127,
                                                value: _controller.penWidth,
                                                onChanged: (v) => _controller.setPenWidth(v),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 44,
                                              child: Text(_controller.penWidth.toStringAsFixed(1)),
                                            ),
                                          ],
                                        ),
                                        // Darkness (opacity)
                                        Row(
                                          children: [
                                            const Icon(Icons.opacity, size: 16),
                                            const SizedBox(width: 8),
                                            const Text('濃さ', style: TextStyle(fontSize: 12)),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Slider(
                                                min: 0.0,
                                                max: 1.0,
                                                divisions: 20,
                                                value: _controller.penOpacity,
                                                onChanged: (v) => _controller.setPenOpacity(v),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 44,
                                              child: Text('${(_controller.penOpacity * 100).round()}%'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                // Opacity slider when active layer is AI layer
                                if (_controller.layers.isNotEmpty && _controller.layers[_controller.activeLayerIndex].isAi)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('透明度', style: TextStyle(fontSize: 12)),
                                        Row(
                                          children: [
                                            const Icon(Icons.opacity, size: 16),
                                            Expanded(
                                              child: Slider(
                                                min: 0.0,
                                                max: 1.0,
                                                divisions: 20,
                                                value: _controller.layers[_controller.activeLayerIndex].opacity,
                                                onChanged: (v) => _controller.setActiveLayerOpacity(v),
                                              ),
                                            ),
                                            Text('${(_controller.layers[_controller.activeLayerIndex].opacity * 100).round()}%'),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                Expanded(
                                  child: ReorderableListView.builder(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    itemCount: _controller.layers.length,
                                    onReorder: _controller.reorderLayers,
                                    buildDefaultDragHandles: false,
                                    itemBuilder: (context, index) {
                                      final layer = _controller.layers[index];
                                      final isActive = index == _controller.activeLayerIndex;
                                      return Material(
                                        key: ValueKey(layer.id),
                                        color: isActive
                                            ? Theme.of(context).colorScheme.primaryContainer
                                            : Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _controller.selectLayer(index),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                            child: Row(
                                              children: [
                                                if (!layer.isAi)
                                                  ReorderableDragStartListener(
                                                    index: index,
                                                    child: const Padding(
                                                      padding: EdgeInsets.symmetric(horizontal: 8),
                                                      child: Icon(Icons.drag_indicator),
                                                    ),
                                                  ),
                                                Expanded(
                                                  child: Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          layer.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      if (layer.isAi)
                                                        const Padding(
                                                          padding: EdgeInsets.only(left: 6),
                                                          child: Icon(Icons.auto_awesome, size: 16),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip: layer.visible ? 'Hide' : 'Show',
                                                  icon: Icon(layer.visible ? Icons.visibility : Icons.visibility_off),
                                                  onPressed: () => _controller.toggleVisibility(index),
                                                ),
                                                if (!layer.isAi)
                                                  IconButton(
                                                    tooltip: 'Delete',
                                                    icon: const Icon(Icons.delete_outline),
                                                    onPressed: () {
                                                      _controller.selectLayer(index);
                                                      _controller.deleteActiveLayer();
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                            // AI Agent tab
                            _AIAgentTab(
                              controller: _controller,
                              chatController: _chatController,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AIAgentTab extends StatelessWidget {
  const _AIAgentTab({required this.controller, required this.chatController});
  final DrawingController controller;
  final TextEditingController chatController;

  @override
  Widget build(BuildContext context) {
    final active = controller.activeAgentStep;
    if (active == null) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: 5,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final step = index + 1;
          return ListTile(
            leading: CircleAvatar(
              radius: 14,
              child: Text('$step'),
            ),
            title: Text('Step $step'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => controller.openAgentStep(step),
          );
        },
      );
    }

    // Special UI for Step 1: Getting started
    if (active == 1) {
      if (!controller.step1Started) {
        return Column(
          children: [
            _AgentHeader(stepLabel: 'Step 1', onBack: controller.closeAgentStep),
            Expanded(
              child: Center(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onPressed: controller.startStep1,
                  icon: const Icon(Icons.rocket_launch_outlined),
                  label: const Text('Getting started'),
                ),
              ),
            ),
          ],
        );
      }

      // Started: show agent comment and images from assets
      return Column(
        children: [
          _AgentHeader(stepLabel: 'Step 1', onBack: controller.closeAgentStep),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('どのイラストをかきたいですか？'),
                  ),
                ),
                ...controller.step1ImagePaths.map((p) => _PreviewTile(
                      path: p,
                      onTap: () => controller.selectStep1Image(p),
                    )),
                const SizedBox(height: 12),
                if (controller.step1Generating)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 8),
                        const CircularProgressIndicator(strokeWidth: 2.5),
                        const SizedBox(width: 12),
                        Text(
                          '下絵を生成中...\n(GEMINI_API_KEY が未設定の場合は入力画像を表示します)',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                if (!controller.step1Generating && controller.step1GeneratedImage != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 4, bottom: 6, top: 2),
                            child: Text('生成結果'),
                          ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              controller.step1GeneratedImage!,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                final bytes = controller.step1GeneratedImage;
                                if (bytes != null) {
                                  controller.addAiLayer(bytes);
                                }
                              },
                              icon: const Icon(Icons.add_photo_alternate_outlined),
                              label: const Text('レイヤーに追加'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    // Default chat UI for other steps
    final messages = controller.agentChats[active] ?? [];

    void sendMessage() {
      final text = chatController.text.trim();
      if (text.isEmpty) return;
      controller.sendAgentMessage(text);
      chatController.clear();
    }

    return Column(
      children: [
        _AgentHeader(stepLabel: 'Step $active チャット', onBack: controller.closeAgentStep),
        Expanded(
          child: ListView.builder(
            key: ValueKey('chat_step_$active'),
            padding: const EdgeInsets.all(12),
            itemCount: messages.length,
            itemBuilder: (context, i) {
              final m = messages[i];
              final isUser = m.role == ChatRole.user;
              final align = isUser ? Alignment.centerRight : Alignment.centerLeft;
              final bubbleColor = isUser
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context).colorScheme.secondaryContainer;
              return Align(
                alignment: align,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  constraints: const BoxConstraints(maxWidth: 220),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(m.text),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: chatController,
                  decoration: const InputDecoration(
                    hintText: 'メッセージを入力...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: sendMessage,
                icon: const Icon(Icons.send),
                tooltip: '送信',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AgentHeader extends StatelessWidget {
  const _AgentHeader({required this.stepLabel, required this.onBack});
  final String stepLabel;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '戻る',
            onPressed: onBack,
          ),
          Text(stepLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile({required this.path, this.onTap});
  final String path;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 1.2,
            child: Image.asset(path, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

class LayersPainter extends CustomPainter {
  LayersPainter(this.layers);

  final List<Layer> layers;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Colors.white;
    canvas.drawRect(Offset.zero & size, bg);

    for (final layer in layers.reversed) {
      if (!layer.visible) continue;
      canvas.saveLayer(Offset.zero & size, Paint());

      // Draw AI image layer if present
      if (layer.image != null) {
        final img = layer.image!;
        final src = ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
        final dst = ui.Rect.fromLTWH(0, 0, size.width, size.height);
        final paint = Paint();
        // Apply opacity for AI layers (and any layer with opacity < 1)
        final double op = (layer.opacity).clamp(0.0, 1.0);
        if (op < 1.0) {
          paint.colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcOver);
          // Use modulate with white and desired alpha by saving a layer with alpha
          // Alternatively, ColorFilter.mode with white*alpha is supported by BlendMode.modulate
          paint.colorFilter = ColorFilter.mode(Colors.white.withOpacity(op), BlendMode.modulate);
        }
        canvas.drawImageRect(img, src, dst, paint);
      }

      // Draw strokes (for non-AI layers or on top of AI image if any)
      for (final stroke in layer.strokes) {
        if (stroke.points.length < 2) continue;
        final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
        for (int i = 1; i < stroke.points.length; i++) {
          path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
        }
        canvas.drawPath(path, stroke.paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant LayersPainter oldDelegate) => true;
}
