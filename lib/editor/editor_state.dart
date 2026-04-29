import 'package:flutter/foundation.dart';

import '../models/clip_segment.dart';

class EditorState extends ChangeNotifier {
  final List<ClipSegment> _segments = <ClipSegment>[];
  int _playheadMs = 0;
  double _speed = 1.0;
  String _aspectRatio = '9:16';
  String? _selectedMemeAsset;
  double _memeVolume = 0.6;
  bool _audioEnhanceEnabled = false;

  List<ClipSegment> get segments => List.unmodifiable(_segments);
  int get playheadMs => _playheadMs;
  double get speed => _speed;
  String get aspectRatio => _aspectRatio;
  String? get selectedMemeAsset => _selectedMemeAsset;
  double get memeVolume => _memeVolume;
  bool get audioEnhanceEnabled => _audioEnhanceEnabled;

  int get totalDurationMs => _segments.fold<int>(0, (sum, s) => sum + (s.durationMs ~/ s.speed));

  void setSegments(List<ClipSegment> value) {
    _segments
      ..clear()
      ..addAll(value);
    notifyListeners();
  }

  void setPlayhead(int ms) {
    _playheadMs = ms.clamp(0, totalDurationMs == 0 ? 0 : totalDurationMs);
    notifyListeners();
  }

  void setSpeed(double value) {
    _speed = value;
    notifyListeners();
  }

  void setAspectRatio(String value) {
    _aspectRatio = value;
    notifyListeners();
  }

  void setMemeAsset(String assetPath) {
    _selectedMemeAsset = assetPath;
    notifyListeners();
  }

  void setMemeVolume(double value) {
    _memeVolume = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  void toggleEnhance() {
    _audioEnhanceEnabled = !_audioEnhanceEnabled;
    notifyListeners();
  }

  void splitAtPlayhead() {
    if (_segments.isEmpty) {
      return;
    }

    var elapsed = 0;
    for (var i = 0; i < _segments.length; i++) {
      final segment = _segments[i];
      final effectiveDuration = segment.durationMs ~/ segment.speed;
      if (_playheadMs <= elapsed + effectiveDuration) {
        final offsetInsideSegment = ((_playheadMs - elapsed) * segment.speed).round();
        final splitPoint = (segment.trimStartMs + offsetInsideSegment)
            .clamp(segment.trimStartMs + 60, segment.trimEndMs - 60);

        if (splitPoint <= segment.trimStartMs || splitPoint >= segment.trimEndMs) {
          return;
        }

        final left = segment.copyWith(
          id: '${segment.id}_a',
          trimEndMs: splitPoint,
          orderIndex: segment.orderIndex,
        );
        final right = segment.copyWith(
          id: '${segment.id}_b',
          trimStartMs: splitPoint,
          orderIndex: segment.orderIndex + 1,
        );

        _segments
          ..removeAt(i)
          ..insert(i, left)
          ..insert(i + 1, right);

        for (var idx = 0; idx < _segments.length; idx++) {
          _segments[idx] = _segments[idx].copyWith(orderIndex: idx);
        }
        notifyListeners();
        return;
      }
      elapsed += effectiveDuration;
    }
  }
}
