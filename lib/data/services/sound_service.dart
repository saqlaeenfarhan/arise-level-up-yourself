import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

enum SystemSoundCue {
  tap,
  questComplete,
  levelUp,
  bossCleared,
  alertFailed,
}

/// Pure-Dart synthesized futuristic HUD sound engine (zero external audio files).
class SoundService {
  SoundService({
    bool enabled = true,
    bool platformSupported = true,
  })  : _enabled = enabled,
        _platformSupported = platformSupported;

  bool _enabled;
  final bool _platformSupported;
  bool _disposed = false;
  AudioPlayer? _player;
  Future<void> _playChain = Future<void>.value();
  final Map<SystemSoundCue, Uint8List> _cache = {};

  bool get enabled => _enabled;

  void setEnabled(bool value) {
    _enabled = value;
  }

  Future<void> play(SystemSoundCue cue) {
    if (!_enabled || !_platformSupported || _disposed) {
      return Future<void>.value();
    }
    _playChain = _playChain.then((_) async {
      if (!_enabled || !_platformSupported || _disposed) return;
      try {
        if (_player == null) {
          final player = AudioPlayer();
          await player.setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                isSpeakerphoneOn: false,
                stayAwake: false,
                contentType: AndroidContentType.sonification,
                usageType: AndroidUsageType.assistanceSonification,
                audioFocus: AndroidAudioFocus.none,
              ),
              iOS: AudioContextIOS(
                category: AVAudioSessionCategory.ambient,
                options: const {AVAudioSessionOptions.mixWithOthers},
              ),
            ),
          );
          if (_disposed) {
            await player.dispose();
            return;
          }
          _player = player;
        }
        final bytes = _cache.putIfAbsent(cue, () => _synthesize(cue));
        await _player!.stop();
        await _player!.play(BytesSource(bytes, mimeType: 'audio/wav'));
      } catch (_) {
        // Gracefully no-op in headless widget/unit tests or unsupported hosts.
      }
    });
    return _playChain;
  }

  Future<void> dispose() async {
    _disposed = true;
    final player = _player;
    _player = null;
    _cache.clear();
    try {
      await player?.dispose();
    } catch (_) {}
  }

  Uint8List _synthesize(SystemSoundCue cue) {
    switch (cue) {
      case SystemSoundCue.tap:
        return _buildWav(const [
          _ToneSegment(freq: 1180, durationMs: 32, gain: 0.25),
        ]);
      case SystemSoundCue.questComplete:
        return _buildWav(const [
          _ToneSegment(freq: 587.33, durationMs: 75, gain: 0.35),
          _ToneSegment(freq: 880.0, durationMs: 130, gain: 0.40),
        ]);
      case SystemSoundCue.levelUp:
        return _buildWav(const [
          _ToneSegment(freq: 523.25, durationMs: 85, gain: 0.38),
          _ToneSegment(freq: 659.25, durationMs: 85, gain: 0.40),
          _ToneSegment(freq: 783.99, durationMs: 95, gain: 0.42),
          _ToneSegment(freq: 1046.50, durationMs: 240, gain: 0.45),
        ]);
      case SystemSoundCue.bossCleared:
        return _buildWav(const [
          _ToneSegment(freq: 392.00, durationMs: 90, gain: 0.40),
          _ToneSegment(freq: 523.25, durationMs: 90, gain: 0.42),
          _ToneSegment(freq: 659.25, durationMs: 100, gain: 0.44),
          _ToneSegment(freq: 783.99, durationMs: 110, gain: 0.46),
          _ToneSegment(freq: 1046.50, durationMs: 300, gain: 0.48),
        ]);
      case SystemSoundCue.alertFailed:
        return _buildWav(const [
          _ToneSegment(freq: 310.0, durationMs: 130, gain: 0.42, harmonic: 0.3),
          _ToneSegment(freq: 0, durationMs: 55, gain: 0.0),
          _ToneSegment(freq: 230.0, durationMs: 220, gain: 0.44, harmonic: 0.35),
        ]);
    }
  }

  /// Generates a 16-bit mono PCM WAV buffer in memory.
  Uint8List _buildWav(List<_ToneSegment> segments, {int sampleRate = 22050}) {
    final samples = <int>[];
    for (final seg in segments) {
      final count = (sampleRate * seg.durationMs / 1000).round();
      for (var i = 0; i < count; i++) {
        if (seg.freq <= 0) {
          samples.add(0);
          continue;
        }
        final t = i / sampleRate;
        final progress = i / count;
        final attack = (i / (sampleRate * 0.006)).clamp(0.0, 1.0);
        final decay = math.pow(1.0 - progress, 1.35).toDouble();
        final env = attack * decay;
        final fundamental = math.sin(2 * math.pi * seg.freq * t);
        final overtone = seg.harmonic > 0
            ? math.sin(2 * math.pi * seg.freq * 2.0 * t) * seg.harmonic
            : math.sin(2 * math.pi * seg.freq * 1.5 * t) * 0.14;
        final value = ((fundamental + overtone) * seg.gain * env * 32767)
            .round()
            .clamp(-32768, 32767);
        samples.add(value);
      }
    }

    final dataSize = samples.length * 2;
    final byteData = ByteData(44 + dataSize);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        byteData.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return byteData.buffer.asUint8List();
  }
}

class _ToneSegment {
  const _ToneSegment({
    required this.freq,
    required this.durationMs,
    required this.gain,
    this.harmonic = 0.0,
  });

  final double freq;
  final int durationMs;
  final double gain;
  final double harmonic;
}
