import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

web.HTMLAudioElement? _activeWebAudio;

web.AudioContext? _webAudioContext;

/// Reads a browser-created blob URL without routing it through package:http.
Future<Uint8List?> readWebAudioBytes(String url) async {
  if (!url.startsWith('blob:')) return null;
  try {
    final response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) return null;
    final buffer = await response.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  } catch (e) {
    debugPrint('[WebAudio] Could not read recorded blob bytes: $e');
    return null;
  }
}

/// Initializes or resumes the Web Audio Context after user interaction.
void initWebAudioContext() {
  try {
    _webAudioContext ??= web.AudioContext();
    if (_webAudioContext!.state == 'suspended') {
      _webAudioContext!.resume().toDart.then((_) {
        debugPrint('[WebAudio] AudioContext resumed successfully.');
      }).catchError((err) {
        debugPrint('[WebAudio] AudioContext resume error: $err');
      });
    }
  } catch (e) {
    debugPrint('[WebAudio] Exception initializing AudioContext: $e');
  }
}

/// Plays a synthesized sine wave test tone (440Hz chime) directly via Web Audio API.
Future<bool> playWebTestTone() async {
  try {
    initWebAudioContext();
    final ctx = _webAudioContext ?? web.AudioContext();
    _webAudioContext = ctx;

    if (ctx.state == 'suspended') {
      await ctx.resume().toDart;
    }

    final osc = ctx.createOscillator();
    final gain = ctx.createGain();

    osc.type = 'sine';
    osc.frequency.value = 440.0; // 440 Hz tone (A4)
    gain.gain.value = 0.5;

    osc.connect(gain);
    gain.connect(ctx.destination);

    final now = ctx.currentTime;
    osc.start(now);
    // Envelope: fade out over 0.8 seconds
    gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.8);
    osc.stop(now + 0.8);

    debugPrint('[WebAudio] Synthesized test tone (440Hz) played via Web Audio API.');
    return true;
  } catch (e) {
    debugPrint('[WebAudio] Error playing synthesized web test tone: $e');
    return false;
  }
}

/// Plays audio using HTML5 Audio Element in Chrome/Web with Web Audio API fallback.
Future<bool> playWebAudio(String url) async {
  try {
    stopWebAudio();
    initWebAudioContext();

    final audio = web.HTMLAudioElement();
    audio.id = 'flutter_web_audio_player';

    // Enable crossOrigin for CORS URLs (e.g. Firebase Storage)
    if (url.startsWith('http://') || url.startsWith('https://')) {
      audio.crossOrigin = 'anonymous';
    }

    audio.src = url;
    audio.volume = 1.0;
    audio.muted = false;
    audio.autoplay = true;
    audio.style.display = 'none';

    // Append to DOM body so Chrome doesn't suppress or garbage collect the element
    web.document.body?.appendChild(audio);
    _activeWebAudio = audio;

    audio.onended = (web.Event e) {
      audio.remove();
      if (_activeWebAudio == audio) {
        _activeWebAudio = null;
      }
    }.toJS;

    audio.onerror = (web.Event e) {
      debugPrint('[WebAudio] HTMLAudioElement playback error.');
      audio.remove();
      if (_activeWebAudio == audio) {
        _activeWebAudio = null;
      }
    }.toJS;

    // Force Chrome HTML5 media engine to load audio stream buffer
    audio.load();

    try {
      final playPromise = audio.play();
      await playPromise.toDart;

      debugPrint('[WebAudio] Playback started successfully via HTMLAudioElement.');
      return true;
    } catch (playErr) {
      debugPrint('[WebAudio] audio.play() rejected: $playErr. Trying Web Audio API decodeAudioData fallback...');
      final fallbackOk = await _playWebAudioContextFallback(url);
      if (fallbackOk) return true;
      return false;
    }
  } catch (e) {
    debugPrint('[WebAudio] Exception playing HTMLAudioElement: $e. Trying Web Audio API fallback...');
    final fallbackOk = await _playWebAudioContextFallback(url);
    if (fallbackOk) return true;

    _activeWebAudio?.remove();
    _activeWebAudio = null;
    return false;
  }
}

/// Fallback audio player using Web Audio API decodeAudioData for Chrome.
Future<bool> _playWebAudioContextFallback(String url) async {
  try {
    initWebAudioContext();
    final ctx = _webAudioContext ?? web.AudioContext();
    _webAudioContext = ctx;

    if (ctx.state == 'suspended') {
      await ctx.resume().toDart;
    }

    Uint8List? bytes;
    if (url.startsWith('data:')) {
      final base64Idx = url.indexOf('base64,');
      if (base64Idx != -1) {
        bytes = base64Decode(url.substring(base64Idx + 7));
      }
    } else if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('blob:')) {
      final resp = await http.get(Uri.parse(url));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        bytes = resp.bodyBytes;
      }
    }

    if (bytes == null || bytes.isEmpty) {
      debugPrint('[WebAudio] Fallback failed: could not fetch audio bytes.');
      return false;
    }

    final jsBuffer = bytes.buffer.toJS;
    final audioBuffer = await ctx.decodeAudioData(jsBuffer).toDart;

    final source = ctx.createBufferSource();
    source.buffer = audioBuffer;
    source.connect(ctx.destination);
    source.start();

    debugPrint('[WebAudio] Fallback playback via Web Audio API decodeAudioData succeeded!');
    return true;
  } catch (e) {
    debugPrint('[WebAudio] Web Audio API decodeAudioData fallback error: $e');
    return false;
  }
}

void stopWebAudio() {
  try {
    if (_activeWebAudio != null) {
      _activeWebAudio!.pause();
      _activeWebAudio!.src = '';
      _activeWebAudio!.remove();
      _activeWebAudio = null;
    }
  } catch (e) {
    debugPrint('[WebAudio] Exception stopping HTMLAudioElement: $e');
  }
}
