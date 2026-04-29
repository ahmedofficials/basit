class ClipSegment {
  const ClipSegment({
    required this.id,
    required this.sourcePath,
    required this.trimStartMs,
    required this.trimEndMs,
    this.speed = 1.0,
    required this.orderIndex,
  });

  final String id;
  final String sourcePath;
  final int trimStartMs;
  final int trimEndMs;
  final double speed;
  final int orderIndex;

  int get durationMs => (trimEndMs - trimStartMs).clamp(0, 1 << 31);

  ClipSegment copyWith({
    String? id,
    String? sourcePath,
    int? trimStartMs,
    int? trimEndMs,
    double? speed,
    int? orderIndex,
  }) {
    return ClipSegment(
      id: id ?? this.id,
      sourcePath: sourcePath ?? this.sourcePath,
      trimStartMs: trimStartMs ?? this.trimStartMs,
      trimEndMs: trimEndMs ?? this.trimEndMs,
      speed: speed ?? this.speed,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }
}
