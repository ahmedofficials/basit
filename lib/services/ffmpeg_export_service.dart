import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/clip_segment.dart';

enum ExportPreset { fast, highQuality }

class FfmpegExportService {
  Future<String> exportProject({
    required List<ClipSegment> segments,
    required String aspectRatio,
    required double speed,
    required bool enhanceAudio,
    required double memeVolume,
    required ExportPreset preset,
    String? memeTrackPath,
  }) async {
    if (segments.isEmpty) {
      throw StateError('No segments to export');
    }

    final tempArtifacts = <String>[];
    try {
      final tempDir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final concatList = await _writeConcatList(segments, tempDir, stamp, tempArtifacts);
      final mergedPath = p.join(tempDir.path, 'basit_merged_$stamp.mp4');
      final outputPath = p.join(tempDir.path, 'basit_export_$stamp.mp4');
      tempArtifacts
        ..add(concatList.path)
        ..add(mergedPath);
      final encodingArgs = _videoEncodingArgs(preset);

      await _runOrThrow(
        '-y -f concat -safe 0 -i "${concatList.path}" -c copy "$mergedPath"',
        context: 'Concatenate segments',
      );

      final videoFilter = _buildVideoFilter(aspectRatio: aspectRatio, speed: speed);
      final audioMain = _buildMainAudioFilter(speed: speed, enhanceAudio: enhanceAudio);
      final resolvedMeme = (memeTrackPath != null && memeTrackPath.isNotEmpty && File(memeTrackPath).existsSync())
          ? memeTrackPath
          : null;

      if (resolvedMeme == null) {
        final command =
            '-y -i "$mergedPath" -vf "$videoFilter" -af "$audioMain" $encodingArgs '
            '-c:a aac -movflags +faststart "$outputPath"';
        await _runOrThrow(command, context: 'Apply visual/audio filters');
      } else {
        final command = '-y -i "$mergedPath" -stream_loop -1 -i "$resolvedMeme" '
            '-filter_complex "[0:v]$videoFilter[v];'
            '[0:a]$audioMain[main];'
            '[1:a]volume=${memeVolume.toStringAsFixed(2)}[meme];'
            '[main][meme]amix=inputs=2:duration=first:dropout_transition=2[a]" '
            '-map "[v]" -map "[a]" $encodingArgs -c:a aac -movflags +faststart "$outputPath"';
        await _runOrThrow(command, context: 'Apply meme audio mix');
      }

      await Gal.putVideo(outputPath);
      return outputPath;
    } catch (e) {
      throw Exception('Export failed safely: $e');
    } finally {
      for (final path in tempArtifacts) {
        try {
          final file = File(path);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (_) {
          // Ignore cleanup errors to avoid masking export result.
        }
      }
    }
  }

  Future<File> _writeConcatList(
    List<ClipSegment> segments,
    Directory tempDir,
    int stamp,
    List<String> tempArtifacts,
  ) async {
    final lines = <String>[];
    var index = 0;

    for (final segment in segments) {
      final clipOut = p.join(tempDir.path, 'piece_${stamp}_$index.mp4');
      final splitCmd = '-y -ss ${segment.trimStartMs / 1000} -to ${segment.trimEndMs / 1000} '
          '-i "${segment.sourcePath}" -c:v libx264 -c:a aac -preset veryfast "$clipOut"';
      await _runOrThrow(splitCmd, context: 'Trim segment ${segment.id}');
      lines.add("file '$clipOut'");
      tempArtifacts.add(clipOut);
      index++;
    }

    final listFile = File(p.join(tempDir.path, 'concat_$stamp.txt'));
    await listFile.writeAsString(lines.join('\n'));
    return listFile;
  }

  String _buildVideoFilter({required String aspectRatio, required double speed}) {
    final dimensions = switch (aspectRatio) {
      '1:1' => (1080, 1080),
      '16:9' => (1920, 1080),
      _ => (1080, 1920),
    };

    return 'setpts=PTS/${speed.toStringAsFixed(2)},'
        'scale=${dimensions.$1}:${dimensions.$2}:force_original_aspect_ratio=decrease,'
        'pad=${dimensions.$1}:${dimensions.$2}:(ow-iw)/2:(oh-ih)/2';
  }

  String _buildMainAudioFilter({
    required double speed,
    required bool enhanceAudio,
  }) {
    final clean = enhanceAudio
        ? 'afftdn=nf=-25,highpass=f=80,lowpass=f=12000,dynaudnorm=f=150:g=15,'
        : '';
    final atempoChain = _buildAtempoChain(speed);
    return '$clean$atempoChain';
  }

  String _buildAtempoChain(double speed) {
    final values = <double>[];
    var rem = speed.clamp(0.5, 4.0);

    while (rem > 2.0) {
      values.add(2.0);
      rem /= 2.0;
    }
    while (rem < 0.5) {
      values.add(0.5);
      rem /= 0.5;
    }
    values.add(rem);

    return values.map((v) => 'atempo=${v.toStringAsFixed(3)}').join(',');
  }

  String _videoEncodingArgs(ExportPreset preset) {
    return switch (preset) {
      ExportPreset.fast => '-c:v libx264 -preset veryfast -crf 24',
      ExportPreset.highQuality => '-c:v libx264 -preset slow -crf 18',
    };
  }

  Future<void> _runOrThrow(String command, {required String context}) async {
    try {
      final session = await FFmpegKit.execute(command);
      await _validateSession(session, context: context);
    } catch (e) {
      throw Exception('$context failed unexpectedly: $e');
    }
  }

  Future<void> _validateSession(FFmpegSession session, {required String context}) async {
    final returnCode = await session.getReturnCode();
    if (ReturnCode.isSuccess(returnCode)) {
      return;
    }
    final output = await session.getAllLogsAsString() ?? await session.getOutput() ?? 'No FFmpeg logs';
    throw Exception('$context failed (code: ${returnCode?.getValue()})\n$output');
  }
}
