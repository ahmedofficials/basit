import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../models/clip_segment.dart';
import '../theme/basit_theme.dart';

class RtlTimeline extends StatefulWidget {
  const RtlTimeline({
    super.key,
    required this.segments,
    required this.playheadMs,
    required this.totalDurationMs,
    required this.onPlayheadChanged,
    required this.onScrubRequested,
  });

  final List<ClipSegment> segments;
  final int playheadMs;
  final int totalDurationMs;
  final ValueChanged<int> onPlayheadChanged;
  final ValueChanged<int> onScrubRequested;

  @override
  State<RtlTimeline> createState() => _RtlTimelineState();
}

class _RtlTimelineState extends State<RtlTimeline> {
  final ScrollController _controller = ScrollController();
  final Map<String, Future<String?>> _thumbFutures = <String, Future<String?>>{};
  static const double _tileWidth = 120;
  bool _suppressScrollEvents = false;
  bool _gestureActive = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTimelineScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollToPlayhead(widget.playheadMs));
  }

  @override
  void didUpdateWidget(covariant RtlTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playheadMs != widget.playheadMs && !_gestureActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollToPlayhead(widget.playheadMs));
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTimelineScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      child: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) {
              _gestureActive = true;
              _handleScrub(details.localPosition.dx, context.size?.width ?? 1);
            },
            onHorizontalDragUpdate: (details) {
              _handleScrub(details.localPosition.dx, context.size?.width ?? 1);
            },
            onHorizontalDragEnd: (_) => _gestureActive = false,
            onTapDown: (details) => _handleScrub(details.localPosition.dx, context.size?.width ?? 1),
            child: ListView.separated(
              controller: _controller,
              reverse: true,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: widget.segments.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final segment = widget.segments[index];
                return _TimelineTile(
                  segment: segment,
                  thumbnailFuture: _getThumbFuture(segment),
                  width: _tileWidth,
                );
              },
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: BasitTheme.pink,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _getThumbFuture(ClipSegment segment) {
    return _thumbFutures.putIfAbsent(segment.id, () {
      return VideoThumbnail.thumbnailFile(
        video: segment.sourcePath,
        imageFormat: ImageFormat.JPEG,
        quality: 60,
      );
    });
  }

  void _onTimelineScroll() {
    if (_suppressScrollEvents || !_controller.hasClients || widget.totalDurationMs <= 0) {
      return;
    }
    final max = _controller.position.maxScrollExtent;
    if (max <= 0) {
      return;
    }
    final ratio = (_controller.offset / max).clamp(0.0, 1.0);
    final ms = (ratio * widget.totalDurationMs).round();
    widget.onPlayheadChanged(ms);
  }

  void _syncScrollToPlayhead(int playheadMs) {
    if (!_controller.hasClients || widget.totalDurationMs <= 0) {
      return;
    }
    final max = _controller.position.maxScrollExtent;
    if (max <= 0) {
      return;
    }
    final ratio = (playheadMs / widget.totalDurationMs).clamp(0.0, 1.0);
    final targetOffset = ratio * max;
    _suppressScrollEvents = true;
    _controller.jumpTo(targetOffset.clamp(0.0, max));
    _suppressScrollEvents = false;
  }

  void _handleScrub(double localDx, double width) {
    if (widget.totalDurationMs <= 0 || width <= 0) {
      return;
    }
    final ratio = (1 - (localDx / width)).clamp(0.0, 1.0);
    final ms = (ratio * widget.totalDurationMs).round();
    widget.onPlayheadChanged(ms);
    widget.onScrubRequested(ms);
    _syncScrollToPlayhead(ms);
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.segment,
    required this.thumbnailFuture,
    required this.width,
  });

  final ClipSegment segment;
  final Future<String?> thumbnailFuture;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BasitTheme.mint, width: 2),
      ),
      child: FutureBuilder<String?>(
        future: thumbnailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(strokeWidth: 2));
          }
          if (snapshot.data == null) {
            return const Center(child: Icon(Icons.video_file_rounded, size: 40));
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.file(File(snapshot.data!), fit: BoxFit.cover),
          );
        },
      ),
    );
  }
}
