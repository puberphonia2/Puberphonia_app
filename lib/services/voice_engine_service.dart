import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Helper to detect audio format, filename extension, and MediaType from raw bytes or path.
class AudioFormatInfo {
  final String filename;
  final MediaType contentType;
  final String extension;

  AudioFormatInfo({
    required this.filename,
    required this.contentType,
    required this.extension,
  });

  static AudioFormatInfo detect(Uint8List? bytes, String? pathOrUrl) {
    String ext = 'wav';
    String mimeSubtype = 'wav';

    // 1. Check path / URL extension first
    if (pathOrUrl != null && pathOrUrl.isNotEmpty) {
      final cleanPath = pathOrUrl.split('?').first.toLowerCase();
      if (cleanPath.endsWith('.webm')) {
        ext = 'webm';
        mimeSubtype = 'webm';
      } else if (cleanPath.endsWith('.wav')) {
        ext = 'wav';
        mimeSubtype = 'wav';
      } else if (cleanPath.endsWith('.m4a')) {
        ext = 'm4a';
        mimeSubtype = 'm4a';
      } else if (cleanPath.endsWith('.mp3')) {
        ext = 'mp3';
        mimeSubtype = 'mpeg';
      } else if (cleanPath.endsWith('.ogg')) {
        ext = 'ogg';
        mimeSubtype = 'ogg';
      } else if (cleanPath.endsWith('.aac')) {
        ext = 'aac';
        mimeSubtype = 'aac';
      }
    }

    // 2. Check Magic Header Bytes (overrides extension if mismatched)
    if (bytes != null && bytes.length >= 4) {
      // EBML / WebM header: 0x1A 0x45 0xDF 0xA3
      if (bytes[0] == 0x1A && bytes[1] == 0x45 && bytes[2] == 0xDF && bytes[3] == 0xA3) {
        ext = 'webm';
        mimeSubtype = 'webm';
      }
      // RIFF WAV header: 0x52 0x49 0x46 0x46
      else if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) {
        ext = 'wav';
        mimeSubtype = 'wav';
      }
      // Ogg header: 0x4F 0x67 0x67 0x53
      else if (bytes[0] == 0x4F && bytes[1] == 0x67 && bytes[2] == 0x67 && bytes[3] == 0x53) {
        ext = 'ogg';
        mimeSubtype = 'ogg';
      }
      // MP3 ID3 header: 0x49 0x44 0x33 or sync word 0xFF 0xFB / 0xFF 0xF3
      else if ((bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) ||
          (bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0)) {
        ext = 'mp3';
        mimeSubtype = 'mpeg';
      }
    }

    final filename = 'audio_input.$ext';
    final contentType = MediaType('audio', mimeSubtype);

    return AudioFormatInfo(
      filename: filename,
      contentType: contentType,
      extension: ext,
    );
  }
}

/// Backend error retaining the original HTTP status, response body and API detail.
class VoiceEngineApiException implements Exception {
  final int statusCode;
  final String responseBody;
  final String detail;

  const VoiceEngineApiException({required this.statusCode, required this.responseBody, required this.detail});

  @override
  String toString() => 'Voice engine request failed (HTTP $statusCode): $detail';
}

/// Centralized API service connecting the Flutter app to the deployed Python Voice Engine backend.
class VoiceEngineService {
  static const String baseUrl = 'https://voice-engine-g3n9.onrender.com';
  static const Duration timeoutDuration = Duration(seconds: 240);

  final http.Client _client;

  VoiceEngineService({http.Client? client}) : _client = client ?? http.Client();

  String _responseDetail(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] != null) return decoded['detail'].toString();
    } catch (_) {}
    return body.isNotEmpty ? body : 'HTTP $statusCode';
  }

  /// Health check endpoint to verify backend connectivity.
  Future<Map<String, dynamic>> checkHealth() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(timeoutDuration);

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Health check failed (HTTP ${response.statusCode}): ${response.body}');
      }
    } catch (e) {
      debugPrint('[VoiceEngineService] Health check error: $e');
      rethrow;
    }
  }

  /// Helper to resolve audio bytes safely from memory, Data URI, HTTP URL, or local file.
  Future<Uint8List?> _resolveAudioBytes({
    Uint8List? audioBytes,
    String? filePath,
    String? audioUrl,
  }) async {
    // 1. Direct raw audio bytes
    if (audioBytes != null && audioBytes.isNotEmpty) {
      return audioBytes;
    }

    // Browser recordings must be supplied as bytes; never GET a blob URL through package:http.
    if (kIsWeb && filePath != null && filePath.startsWith('blob:') &&
        (audioBytes == null || audioBytes.isEmpty)) {
      throw Exception('Browser audio bytes were not supplied. Please record the audio again.');
    }

    // 2. Data URI (data:audio/...)
    if (filePath != null && filePath.startsWith('data:audio/')) {
      final idx = filePath.indexOf('base64,');
      if (idx != -1) {
        return base64Decode(filePath.substring(idx + 7));
      }
    }
    if (audioUrl != null && audioUrl.startsWith('data:audio/')) {
      final idx = audioUrl.indexOf('base64,');
      if (idx != -1) {
        return base64Decode(audioUrl.substring(idx + 7));
      }
    }

    // 3. Remote HTTP / HTTPS URL (e.g. Firebase Storage URL)
    final targetUrl = (audioUrl != null && audioUrl.startsWith('http'))
        ? audioUrl
        : ((filePath != null && filePath.startsWith('http')) ? filePath : null);

    if (targetUrl != null) {
      debugPrint('[VoiceEngineService] Fetching audio bytes from permanent HTTP storage URL.');
      final resp = await _client.get(Uri.parse(targetUrl)).timeout(timeoutDuration);
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        return resp.bodyBytes;
      } else {
        throw Exception('Failed to download audio from Storage URL (HTTP ${resp.statusCode}).');
      }
    }

    // 4. Local File System Path (Native Android / iOS only, NOT blob: on Web)
    if (filePath != null && filePath.isNotEmpty && !filePath.startsWith('blob:')) {
      if (!kIsWeb) {
        final file = File(filePath);
        if (file.existsSync()) {
          return await file.readAsBytes();
        }
      }
    }

    return null;
  }

  /// Extracts voice feature representation from a reference or practice audio file.
  /// Calls `POST /extract-features` with `audio` multipart file.
  Future<Map<String, dynamic>> extractFeatures({
    Uint8List? audioBytes,
    String? filePath,
    String? audioUrl,
  }) async {
    try {
      debugPrint('[VoiceEngineService] Resolving audio bytes for feature extraction...');
      final payloadBytes = await _resolveAudioBytes(
        audioBytes: audioBytes,
        filePath: filePath,
        audioUrl: audioUrl,
      );

      if (payloadBytes == null || payloadBytes.isEmpty) {
        throw Exception('No audio data available to extract features from.');
      }

      final formatInfo = AudioFormatInfo.detect(payloadBytes, filePath ?? audioUrl);
      debugPrint('[VoiceEngineService] Sending filename=${formatInfo.filename}, mime=${formatInfo.contentType}, bytes=${payloadBytes.length}');

      final uri = Uri.parse('$baseUrl/extract-features');
      final request = http.MultipartRequest('POST', uri);

      final multipartFile = http.MultipartFile.fromBytes(
        'audio',
        payloadBytes,
        filename: formatInfo.filename,
        contentType: formatInfo.contentType,
      );
      request.files.add(multipartFile);

      final streamedResponse = await request.send().timeout(timeoutDuration);
      final response = await http.Response.fromStream(streamedResponse).timeout(timeoutDuration);

      debugPrint('[VoiceEngineService] extract-features status: ${response.statusCode}, body length: ${response.body.length}');

      if (response.statusCode == 200) {
        final jsonMap = jsonDecode(response.body) as Map<String, dynamic>;
        if (jsonMap.containsKey('detail')) {
          final detailMsg = jsonMap['detail'].toString();
          debugPrint('[VoiceEngineService] extract-features 200 with detail: $detailMsg');
          throw Exception(detailMsg);
        }
        return jsonMap;
      } else {
        final errorDetail = _responseDetail(response.body, response.statusCode);
        debugPrint('[VoiceEngineService] extract-features HTTP ${response.statusCode}: ${response.body}');
        throw VoiceEngineApiException(statusCode: response.statusCode, responseBody: response.body, detail: errorDetail);
      }
    } catch (e) {
      debugPrint('[VoiceEngineService] extractFeatures error: $e');
      rethrow;
    }
  }

  /// Verifies a patient's recorded exercise against doctor's reference features.
  /// Calls `POST /verify-exercise` with `audio` multipart file and `reference_features` JSON string.
  Future<Map<String, dynamic>> verifyExercise({
    required Map<String, dynamic> referenceFeatures,
    Uint8List? patientAudioBytes,
    String? patientAudioPath,
    String? patientAudioUrl,
  }) async {
    try {
      debugPrint('[VoiceEngineService] Verifying patient recorded exercise against reference features...');
      final payloadBytes = await _resolveAudioBytes(
        audioBytes: patientAudioBytes,
        filePath: patientAudioPath,
        audioUrl: patientAudioUrl,
      );

      if (payloadBytes == null || payloadBytes.isEmpty) {
        throw Exception('No patient audio recording available for verification.');
      }

      final formatInfo = AudioFormatInfo.detect(payloadBytes, patientAudioPath ?? patientAudioUrl);
      debugPrint('[VoiceEngineService] Verify sending filename=${formatInfo.filename}, mime=${formatInfo.contentType}, bytes=${payloadBytes.length}');

      final uri = Uri.parse('$baseUrl/verify-exercise');
      final request = http.MultipartRequest('POST', uri);

      final multipartFile = http.MultipartFile.fromBytes(
        'audio',
        payloadBytes,
        filename: formatInfo.filename,
        contentType: formatInfo.contentType,
      );
      request.files.add(multipartFile);

      final refJsonStr = jsonEncode(referenceFeatures);
      request.fields['reference_features'] = refJsonStr;

      final streamedResponse = await request.send().timeout(timeoutDuration);
      final response = await http.Response.fromStream(streamedResponse).timeout(timeoutDuration);

      debugPrint('[VoiceEngineService] verify-exercise status: ${response.statusCode}, body length: ${response.body.length}');

      if (response.statusCode == 200) {
        final jsonMap = jsonDecode(response.body) as Map<String, dynamic>;
        if (jsonMap.containsKey('detail')) {
          final detailMsg = jsonMap['detail'].toString();
          debugPrint('[VoiceEngineService] verify-exercise 200 with detail: $detailMsg');
          throw Exception(detailMsg);
        }
        return jsonMap;
      } else {
        final errorDetail = _responseDetail(response.body, response.statusCode);
        debugPrint('[VoiceEngineService] verify-exercise HTTP ${response.statusCode}: ${response.body}');
        throw VoiceEngineApiException(statusCode: response.statusCode, responseBody: response.body, detail: errorDetail);
      }
    } catch (e) {
      debugPrint('[VoiceEngineService] verifyExercise error: $e');
      rethrow;
    }
  }

  void dispose() {
    _client.close();
  }
}
