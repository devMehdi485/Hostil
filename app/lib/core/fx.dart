import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum Sfx { tap, pop, leave, whoosh, submit, vote, error, tick, timeup, jingle, drumroll, reveal, points, sad, fanfare, unlock }

enum Music { lounge, sneaky }

enum Buzz { light, medium, heavy, success, error }

/// Sons, musique et vibrations. Statique : un bouton n'a pas à savoir d'où vient le son.
abstract final class Fx {
  static bool sounds = true, haptics = true;
  static double musicLevel = 0.5;

  /// Faux dans les tests : aucun greffon audio n'y existe.
  static bool available = true;

  static final _players = <Sfx, AudioPlayer>{};
  static AudioPlayer? _musicPlayer;
  static Music? _music;
  static double _musicVolume = 0;
  static Timer? _fade;

  static final _context = AudioContext(
    // Aucun focus demandé : le jeu se mélange à la playlist de la soirée au lieu de la couper.
    android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none, contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game),
  );

  static Future<void> warmUp() async {
    if (!available) return;
    try {
      if (!kIsWeb) await AudioPlayer.global.setAudioContext(_context);
      for (final s in Sfx.values) {
        final p = AudioPlayer(playerId: 'fx_${s.name}');
        _players[s] = p;
        await p.setReleaseMode(ReleaseMode.stop);
        if (!kIsWeb && s.index <= Sfx.tick.index) await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setSource(AssetSource('sounds/${s.name}.ogg'));
      }
    } catch (e) {
      debugPrint('Audio indisponible : $e');
    }
  }

  static void play(Sfx s, {double volume = 1}) {
    if (!sounds || !available) return;
    final p = _players[s];
    if (p == null) return;
    unawaited(() async {
      try {
        await p.stop();
        await p.setVolume(volume);
        await p.resume();
      } catch (_) {}
    }());
  }

  static void buzz(Buzz b) {
    if (!haptics || !available) return;
    switch (b) {
      case Buzz.light:
        HapticFeedback.selectionClick();
      case Buzz.medium:
        HapticFeedback.lightImpact();
      case Buzz.heavy:
        HapticFeedback.heavyImpact();
      case Buzz.success:
        HapticFeedback.mediumImpact();
        Timer(const Duration(milliseconds: 110), HapticFeedback.lightImpact);
      case Buzz.error:
        HapticFeedback.heavyImpact();
        Timer(const Duration(milliseconds: 90), HapticFeedback.heavyImpact);
    }
  }

  /// Change de musique en fondu. `null` : silence.
  static void music(Music? m) {
    if (!available || m == _music) return;
    _music = m;
    _fadeTo(0, () async {
      final p = _musicPlayer ??= AudioPlayer(playerId: 'music');
      await p.stop();
      if (_music == null) return;
      await p.setReleaseMode(ReleaseMode.loop);
      await p.play(AssetSource('sounds/${_music!.name}.ogg'), volume: 0);
      _fadeTo(musicLevel, null);
    });
  }

  static void setMusicLevel(double v) {
    musicLevel = v;
    if (_music != null) _fadeTo(v, null);
  }

  /// Baisse la musique pendant que l'animateur parle.
  static void duck(bool on) {
    if (_music != null) _fadeTo(on ? musicLevel * 0.25 : musicLevel, null);
  }

  static void _fadeTo(double target, Future<void> Function()? then) {
    _fade?.cancel();
    _fade = Timer.periodic(const Duration(milliseconds: 40), (t) async {
      final step = (target - _musicVolume).clamp(-0.05, 0.05);
      _musicVolume += step;
      final done = (target - _musicVolume).abs() < 0.001;
      if (done) t.cancel();
      try {
        await _musicPlayer?.setVolume(_musicVolume);
        if (done) await then?.call();
      } catch (_) {}
    });
  }

  static void pauseAll() {
    try {
      _musicPlayer?.pause();
    } catch (_) {}
  }

  static void resumeAll() {
    if (_music == null) return;
    try {
      _musicPlayer?.resume();
    } catch (_) {}
  }
}
