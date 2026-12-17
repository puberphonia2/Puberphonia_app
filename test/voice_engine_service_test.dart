import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:puberphonia_voice_app/services/voice_engine_service.dart';

void main() {
  group('AudioFormatInfo Tests', () {
    test('Detects WebM format from magic header bytes 0x1A 0x45 0xDF 0xA3', () {
      final webmHeader = Uint8List.fromList([0x1A, 0x45, 0xDF, 0xA3, 0x01, 0x02]);
      final info = AudioFormatInfo.detect(webmHeader, 'blob:http://localhost/uuid');

      expect(info.extension, equals('webm'));
      expect(info.filename, equals('audio_input.webm'));
      expect(info.contentType.toString(), equals('audio/webm'));
    });

    test('Detects WAV format from RIFF magic header bytes', () {
      final wavHeader = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0x00, 0x00]);
      final info = AudioFormatInfo.detect(wavHeader, 'reference.wav');

      expect(info.extension, equals('wav'));
      expect(info.filename, equals('audio_input.wav'));
      expect(info.contentType.toString(), equals('audio/wav'));
    });

    test('Detects M4A format from path extension', () {
      final info = AudioFormatInfo.detect(null, 'recording.m4a');

      expect(info.extension, equals('m4a'));
      expect(info.filename, equals('audio_input.m4a'));
      expect(info.contentType.toString(), equals('audio/m4a'));
    });
  });
}
