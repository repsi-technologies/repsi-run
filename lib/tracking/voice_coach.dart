import 'package:flutter_tts/flutter_tts.dart';

/// Spoken cues through the phone's own speech engine (free and offline).
class VoiceCoach {
  final FlutterTts _tts = FlutterTts();
  bool enabled = true;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.5); // normal speed for this plugin
      await _tts.setQueueMode(1); // queue cues instead of cutting them off
      await _tts.setAudioAttributesForNavigation();
      _ready = true;
    } catch (_) {
      // No speech engine on this phone: the run still records, silently.
    }
  }

  Future<void> say(String text) async {
    if (!enabled) return;
    try {
      // Audio focus lowers your music while the coach is talking.
      await _tts.speak(text, focus: true);
    } catch (_) {
      // A missed cue must never interrupt a run.
    }
  }
}
