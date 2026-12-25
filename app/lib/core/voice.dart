import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'catalog.dart';
import 'fx.dart';

/// La voix de l'animateur : synthèse vocale du téléphone, réglée pour chaque personnage.
abstract final class Voice {
  static final _tts = FlutterTts();
  static bool _ready = false;
  static final speaking = ValueNotifier(false);

  static Future<bool> _prepare() async {
    if (_ready) return true;
    if (!Fx.available) return false;
    try {
      await _tts.setLanguage('fr-FR');
      _tts.setStartHandler(() {
        speaking.value = true;
        Fx.duck(true);
      });
      void end() {
        speaking.value = false;
        Fx.duck(false);
      }

      _tts.setCompletionHandler(end);
      _tts.setCancelHandler(end);
      _tts.setErrorHandler((_) => end());
      return _ready = true;
    } catch (e) {
      debugPrint('Voix indisponible : $e');
      return false;
    }
  }

  static Future<void> say(String hostId, String text) async {
    if (!await _prepare()) return;
    final h = hostOf(hostId);
    try {
      await _tts.stop();
      await _tts.setPitch(h.pitch);
      await _tts.setSpeechRate(h.rate);
      await _tts.speak(text.replaceAll('___', 'blanc').replaceAll(RegExp('[«»]'), ''));
    } catch (_) {}
  }

  static void stop() {
    if (_ready) unawaited(_tts.stop().then((_) {}, onError: (_) {}));
  }
}
