import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:video_player/video_player.dart';

import '../editor/editor_state.dart';
import '../editor/rtl_timeline.dart';
import '../services/ffmpeg_export_service.dart';
import '../theme/basit_theme.dart';
import '../widgets/basit_pill_button.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.state});

  final EditorState state;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final FfmpegExportService _ffmpegExportService = FfmpegExportService();
  VideoPlayerController? _controller;
  bool _exporting = false;
  bool _ignoreVideoTick = false;

  static const _ratios = ['9:16', '1:1', '16:9'];
  static const _speeds = [0.5, 1.0, 2.0, 4.0];

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_refresh);
    _loadPreview();
  }

  @override
  void dispose() {
    widget.state.removeListener(_refresh);
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _loadPreview() async {
    final first = widget.state.segments.isNotEmpty ? widget.state.segments.first.sourcePath : null;
    if (first == null || !File(first).existsSync()) {
      return;
    }
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    final c = VideoPlayerController.file(File(first));
    await c.initialize();
    c.addListener(_onVideoTick);
    setState(() => _controller = c);
  }

  void _onVideoTick() {
    if (_ignoreVideoTick) {
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    widget.state.setPlayhead(controller.value.position.inMilliseconds);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('محرر بسيط'),
        actions: [
          IconButton(onPressed: _exporting ? null : _saveProject, icon: const Icon(Icons.save_alt_rounded)),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildPreviewCard(),
            const SizedBox(height: 12),
            _buildAspectSelector(),
            const SizedBox(height: 12),
            _buildSpeedSelector(),
            const SizedBox(height: 12),
            _buildMemeVolumeControl(),
            const SizedBox(height: 12),
            RtlTimeline(
              segments: widget.state.segments,
              playheadMs: widget.state.playheadMs,
              totalDurationMs: _timelineDurationMs,
              onPlayheadChanged: widget.state.setPlayhead,
              onScrubRequested: _onTimelineScrub,
            ),
            const SizedBox(height: 12),
            _buildToolDock(),
            if (_exporting) ...[
              const SizedBox(height: 18),
              const LinearProgressIndicator(color: BasitTheme.mint),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard() {
    final ratio = switch (widget.state.aspectRatio) {
      '1:1' => 1.0,
      '16:9' => 16 / 9,
      _ => 9 / 16,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: AspectRatio(
        aspectRatio: ratio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _controller == null
                  ? const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFDFE6EE)),
                      child: Center(child: Icon(Icons.video_camera_front_rounded, size: 54)),
                    )
                  : VideoPlayer(_controller!),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: BasitPillButton(
                    label: _isPlaying ? 'إيقاف' : 'تشغيل',
                    icon: _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                    backgroundColor: BasitTheme.mint,
                    onTap: _togglePlayPause,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAspectSelector() {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        reverse: true,
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final value = _ratios[index];
          final selected = value == widget.state.aspectRatio;
          return ChoiceChip(
            label: Text(value),
            selected: selected,
            selectedColor: BasitTheme.pink,
            onSelected: (_) => widget.state.setAspectRatio(value),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: _ratios.length,
      ),
    );
  }

  Widget _buildSpeedSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          const Text('السرعة'),
          const SizedBox(width: 12),
          Expanded(
            child: Slider(
              value: widget.state.speed,
              min: 0.5,
              max: 4,
              divisions: 3,
              label: '${widget.state.speed}x',
              onChanged: (value) {
                final picked = _speeds.reduce((a, b) => (value - a).abs() < (value - b).abs() ? a : b);
                widget.state.setSpeed(picked);
              },
            ),
          ),
          Text('${widget.state.speed}x'),
        ],
      ),
    );
  }

  Widget _buildToolDock() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        BasitPillButton(label: 'قص', icon: Icons.content_cut_rounded, onTap: widget.state.splitAtPlayhead),
        BasitPillButton(label: 'تحسين', icon: Icons.auto_fix_high_rounded, onTap: widget.state.toggleEnhance),
        BasitPillButton(label: 'ميمز', icon: Icons.emoji_emotions_rounded, onTap: _pickMeme),
        BasitPillButton(label: 'صوت', icon: Icons.graphic_eq_rounded, onTap: () {}),
        BasitPillButton(label: 'نص', icon: Icons.title_rounded, onTap: () {}),
      ],
    );
  }

  Widget _buildMemeVolumeControl() {
    final hasMeme = widget.state.selectedMemeAsset != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          const Text('صوت الميم'),
          const SizedBox(width: 12),
          Expanded(
            child: Slider(
              value: widget.state.memeVolume,
              min: 0,
              max: 1,
              divisions: 10,
              label: '${(widget.state.memeVolume * 100).round()}%',
              onChanged: hasMeme ? widget.state.setMemeVolume : null,
            ),
          ),
          Text('${(widget.state.memeVolume * 100).round()}%'),
        ],
      ),
    );
  }

  void _pickMeme() {
    final options = const [
      'assets/memes/sample.mp3',
      'assets/memes/happy.mp3',
      'assets/memes/fail.mp3',
    ];

    showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          shrinkWrap: true,
          itemCount: options.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.8),
          itemBuilder: (context, index) {
            final item = options[index];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  widget.state.setMemeAsset(item);
                  Navigator.pop(context);
                },
                child: Center(child: Text(p.basename(item))),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _saveProject() async {
    final preset = await _askExportPreset();
    if (preset == null) {
      return;
    }
    setState(() => _exporting = true);
    String? memePath;
    try {
      memePath = await _resolveMemePathForExport(widget.state.selectedMemeAsset);
      final out = await _ffmpegExportService.exportProject(
        segments: widget.state.segments,
        aspectRatio: widget.state.aspectRatio,
        speed: widget.state.speed,
        enhanceAudio: widget.state.audioEnhanceEnabled,
        memeVolume: widget.state.memeVolume,
        preset: preset,
        memeTrackPath: memePath,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم الحفظ: $out')));
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('فشل الحفظ: $e')));
    } finally {
      if (memePath != null) {
        try {
          final file = File(memePath);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (_) {
          // Ignore cleanup errors.
        }
      }
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  int get _timelineDurationMs {
    final controllerMs = _controller?.value.isInitialized == true
        ? _controller!.value.duration.inMilliseconds
        : 0;
    if (controllerMs > 0) {
      return controllerMs;
    }
    return widget.state.totalDurationMs;
  }

  Future<void> _onTimelineScrub(int positionMs) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    _ignoreVideoTick = true;
    try {
      await controller.seekTo(Duration(milliseconds: positionMs));
    } finally {
      _ignoreVideoTick = false;
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<String?> _resolveMemePathForExport(String? assetPath) async {
    if (assetPath == null || assetPath.isEmpty) {
      return null;
    }
    try {
      final data = await rootBundle.load(assetPath);
      final temp = Directory.systemTemp.path;
      final path = p.join(temp, 'basit_meme_${p.basename(assetPath)}');
      final file = File(path);
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  bool get _isPlaying => _controller?.value.isPlaying ?? false;

  Future<ExportPreset?> _askExportPreset() {
    return showModalBottomSheet<ExportPreset>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.flash_on_rounded),
                title: const Text('تصدير سريع'),
                subtitle: const Text('أسرع حفظ بحجم أصغر'),
                onTap: () => Navigator.pop(context, ExportPreset.fast),
              ),
              ListTile(
                leading: const Icon(Icons.high_quality_rounded),
                title: const Text('جودة عالية'),
                subtitle: const Text('ملف أكبر وجودة أفضل'),
                onTap: () => Navigator.pop(context, ExportPreset.highQuality),
              ),
            ],
          ),
        );
      },
    );
  }
}
