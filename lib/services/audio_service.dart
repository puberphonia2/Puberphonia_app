import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import 'web_audio_stub.dart'
    if (dart.library.js_interop) 'web_audio_real.dart'
    if (dart.library.html) 'web_audio_real.dart';

/// Helper to generate a 440 Hz PCM WAV audio byte array in memory (16-bit, 44.1kHz mono).
Uint8List generateSineWaveWav({int frequency = 440, double durationSeconds = 0.8, int sampleRate = 44100}) {
  final numSamples = (sampleRate * durationSeconds).toInt();
  final dataSize = numSamples * 2; // 16-bit = 2 bytes per sample
  final fileSize = 36 + dataSize;

  final bytes = Uint8List(44 + dataSize);
  final buffer = ByteData.view(bytes.buffer);

  // RIFF Header
  buffer.setUint8(0, 0x52); // 'R'
  buffer.setUint8(1, 0x49); // 'I'
  buffer.setUint8(2, 0x46); // 'F'
  buffer.setUint8(3, 0x46); // 'F'
  buffer.setUint32(4, fileSize, Endian.little);
  buffer.setUint8(8, 0x57); // 'W'
  buffer.setUint8(9, 0x41); // 'A'
  buffer.setUint8(10, 0x56); // 'V'
  buffer.setUint8(11, 0x45); // 'E'

  // fmt chunk
  buffer.setUint8(12, 0x66); // 'f'
  buffer.setUint8(13, 0x6D); // 'm'
  buffer.setUint8(14, 0x74); // 't'
  buffer.setUint8(15, 0x20); // ' '
  buffer.setUint32(16, 16, Endian.little);
  buffer.setUint16(20, 1, Endian.little); // PCM format
  buffer.setUint16(22, 1, Endian.little); // 1 Channel (Mono)
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little);
  buffer.setUint16(32, 2, Endian.little);
  buffer.setUint16(34, 16, Endian.little);

  // data chunk
  buffer.setUint8(36, 0x64); // 'd'
  buffer.setUint8(37, 0x61); // 'a'
  buffer.setUint8(38, 0x74); // 't'
  buffer.setUint8(39, 0x61); // 'a'
  buffer.setUint32(40, dataSize, Endian.little);

  // Generate PCM Sine Wave Samples with smooth envelope
  for (int i = 0; i < numSamples; i++) {
    final t = i / sampleRate;
    final envelope = (1.0 - (i / numSamples)).clamp(0.0, 1.0);
    final sampleVal = (math.sin(2 * math.pi * frequency * t) * 32767 * envelope * 0.7).toInt();
    buffer.setInt16(44 + i * 2, sampleVal, Endian.little);
  }

  return bytes;
}

/// Helper function to detect MIME type from path extension or raw magic bytes.
String detectMimeType(String? path, Uint8List? bytes) {
  if (path != null && path.isNotEmpty) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.mp3')) return 'audio/mp3';
    if (lower.endsWith('.m4a')) return 'audio/m4a';
    if (lower.endsWith('.aac')) return 'audio/aac';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.webm')) return 'audio/webm';
  }
  if (bytes != null && bytes.length > 4) {
    if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) {
      return 'audio/wav';
    }
    if ((bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) ||
        (bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0)) {
      return 'audio/mp3';
    }
    if (bytes[0] == 0x4F && bytes[1] == 0x67 && bytes[2] == 0x67 && bytes[3] == 0x53) {
      return 'audio/ogg';
    }
    if (bytes[0] == 0x1A && bytes[1] == 0x45 && bytes[2] == 0xDF && bytes[3] == 0xA3) {
      return 'audio/webm';
    }
  }
  return kIsWeb ? 'audio/webm' : 'audio/m4a';
}

/// Helper service managing Voice Audio Recording and Reference Audio Playback.
class AudioService {
  AudioRecorder? _recorder;
  AudioPlayer? _player;

  bool _isRecording = false;
  bool _isPlaying = false;
  String? _currentRecordingPath;
  Uint8List? _currentRecordingBytes;
  int _recordingDurationSeconds = 0;
  Timer? _recordingTimer;

  bool get isRecording => _isRecording;
  bool get isPlaying => _isPlaying;
  String? get currentRecordingPath => _currentRecordingPath;
  Uint8List? get currentRecordingBytes => _currentRecordingBytes;
  int get recordingDurationSeconds => _recordingDurationSeconds;

  AudioService() {
    _initService();
  }

  void _initService() {
    try {
      _recorder = AudioRecorder();
      _player = AudioPlayer();

      // Configure global audio context for mobile speaker output
      if (!kIsWeb) {
        AudioPlayer.global.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              stayAwake: true,
              contentType: AndroidContentType.music,
              usageType: AndroidUsageType.media,
              audioFocus: AndroidAudioFocus.gain,
            ),
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.playAndRecord,
              options: {
                AVAudioSessionOptions.defaultToSpeaker,
                AVAudioSessionOptions.mixWithOthers,
              },
            ),
          ),
        );
      }

      _player?.onPlayerStateChanged.listen((state) {
        _isPlaying = (state == PlayerState.playing);
        debugPrint('[AudioDiagnostic] PlayerState: $state');
      });

      _player?.onDurationChanged.listen((duration) {
        debugPrint('[AudioDiagnostic] Audio Duration: ${duration.inMilliseconds} ms (${duration.inSeconds}s)');
      });

      _player?.onPositionChanged.listen((position) {
        debugPrint('[AudioDiagnostic] Playback Position: ${position.inMilliseconds} ms');
      });

      _player?.onLog.listen((log) {
        debugPrint('[AudioDiagnostic] AudioPlayer Log: $log');
      });
    } catch (e) {
      debugPrint('[AudioDiagnostic] AudioService init error: $e');
    }
  }

  /// Starts recording audio using web-supported Opus encoder on Web and AAC-LC on Native.
  Future<bool> startRecording() async {
    try {
      _recorder ??= AudioRecorder();
      final hasPerm = await _recorder!.hasPermission();
      debugPrint('[AudioDiagnostic] Microphone permission granted: $hasPerm');
      if (!hasPerm) {
        return false;
      }

      String filePath = '';
      if (kIsWeb) {
        filePath = '';
        debugPrint('[AudioDiagnostic] Starting Web AudioRecorder (Opus / WebM encoder)...');
        await _recorder!.start(
          const RecordConfig(
            encoder: AudioEncoder.opus,
            numChannels: 1,
            sampleRate: 44100,
            bitRate: 128000,
          ),
          path: filePath,
        );
      } else {
        try {
          final tempDir = await getTemporaryDirectory();
          filePath = '${tempDir.path}/ref_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
        } catch (e) {
          debugPrint('[AudioDiagnostic] getTemporaryDirectory error: $e');
          filePath = 'ref_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
        }

        debugPrint('[AudioDiagnostic] Starting Native AudioRecorder (AAC-LC, $filePath)...');
        await _recorder!.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            numChannels: 1,
            sampleRate: 44100,
            bitRate: 128000,
          ),
          path: filePath,
        );
      }

      _isRecording = true;
      _currentRecordingBytes = null;
      _currentRecordingPath = filePath.isNotEmpty ? filePath : 'web_ref_audio_${DateTime.now().millisecondsSinceEpoch}';
      _recordingDurationSeconds = 0;

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        _recordingDurationSeconds++;
      });

      return true;
    } catch (e) {
      debugPrint('[AudioDiagnostic] startRecording error: $e');
      _isRecording = false;
      return false;
    }
  }

  /// Stops audio recording and returns the local file path or reference path.
  Future<String?> stopRecording() async {
    try {
      _recordingTimer?.cancel();
      _isRecording = false;

      if (_recorder != null) {
        final path = await _recorder!.stop();
        debugPrint('[AudioDiagnostic] Stopped recording. Output path/URL: $path');
        _currentRecordingPath = (path != null && path.isNotEmpty) ? path : _currentRecordingPath;
        if (kIsWeb && _currentRecordingPath?.startsWith('blob:') == true) {
          _currentRecordingBytes = await readWebAudioBytes(_currentRecordingPath!);
          debugPrint('[AudioDiagnostic] Captured browser recording bytes: ${_currentRecordingBytes?.length ?? 0}');
        }
        return _currentRecordingPath;
      }
      return _currentRecordingPath;
    } catch (e) {
      debugPrint('[AudioDiagnostic] stopRecording error: $e');
      _isRecording = false;
      return _currentRecordingPath;
    }
  }

  /// Plays audio using HTML5 Audio Element on Web and AudioPlayer on Native.
  Future<bool> playAudio(String audioPathOrUrl) async {
    try {
      if (audioPathOrUrl.isEmpty) {
        debugPrint('[AudioDiagnostic] playAudio error: audioPathOrUrl is empty');
        return false;
      }

      final sourceType = audioPathOrUrl.startsWith('http') ? 'remote audio' :
          (audioPathOrUrl.startsWith('blob:') ? 'browser blob' : 'local/data audio');
      debugPrint('[AudioDiagnostic] Playing $sourceType (isWeb: $kIsWeb)');

      if (kIsWeb) {
        final success = await playWebAudio(audioPathOrUrl);
        _isPlaying = success;
        return success;
      }

      _player ??= AudioPlayer();
      await _player!.stop();

      // Force volume to 100% full unmuted output
      await _player!.setVolume(1.0);

      if (audioPathOrUrl.startsWith('http://') || audioPathOrUrl.startsWith('https://')) {
        await _player!.play(UrlSource(audioPathOrUrl), volume: 1.0);
      } else if (audioPathOrUrl.startsWith('data:audio/')) {
        final base64Index = audioPathOrUrl.indexOf('base64,');
        if (base64Index != -1) {
          final base64Data = audioPathOrUrl.substring(base64Index + 7);
          final bytes = base64Decode(base64Data);
          await _player!.play(BytesSource(bytes), volume: 1.0);
        } else {
          await _player!.play(UrlSource(audioPathOrUrl), volume: 1.0);
        }
      } else {
        final file = File(audioPathOrUrl);
        debugPrint('[AudioDiagnostic] Native file exists: ${file.existsSync()}, size: ${file.existsSync() ? file.lengthSync() : 0} bytes');
        await _player!.play(DeviceFileSource(audioPathOrUrl), volume: 1.0);
      }

      _isPlaying = true;
      return true;
    } catch (e) {
      debugPrint('[AudioDiagnostic] playAudio exception: $e');
      _isPlaying = false;
      return false;
    }
  }

  /// Plays a reliable synthesized 440Hz test chime sound to verify speaker & Web Audio output.
  Future<bool> playSampleSound() async {
    debugPrint('[AudioDiagnostic] Playing synthetic 440Hz speaker test tone...');
    if (kIsWeb) {
      return await playWebTestTone();
    } else {
      try {
        _player ??= AudioPlayer();
        await _player!.stop();
        await _player!.setVolume(1.0);
        final wavBytes = generateSineWaveWav();
        await _player!.play(BytesSource(wavBytes), volume: 1.0);
        _isPlaying = true;
        return true;
      } catch (e) {
        debugPrint('[AudioDiagnostic] Error playing native test sample: $e');
        return false;
      }
    }
  }

  /// Stops current audio playback.
  Future<void> stopPlayback() async {
    try {
      if (kIsWeb) {
        stopWebAudio();
        _isPlaying = false;
        return;
      }

      if (_player != null) {
        await _player!.stop();
        _isPlaying = false;
      }
    } catch (e) {
      debugPrint('[AudioDiagnostic] stopPlayback error: $e');
    }
  }

  /// Clears the current recording file and resets duration.
  void deleteCurrentRecording() {
    try {
      if (_currentRecordingPath != null && !kIsWeb) {
        final file = File(_currentRecordingPath!);
        if (file.existsSync()) {
          file.deleteSync();
        }
      }
    } catch (e) {
      debugPrint('[AudioDiagnostic] deleteCurrentRecording error: $e');
    } finally {
      _currentRecordingPath = null;
      _recordingDurationSeconds = 0;
      _recordingTimer?.cancel();
    }
  }

  void dispose() {
    _recordingTimer?.cancel();
    _recorder?.dispose();
    _player?.dispose();
  }
}
