import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../core/session.dart';
import '../core/voice.dart';
import '../design/art.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../screens/shop.dart';
import 'hud.dart';
import 'lobby.dart';
import 'moments.dart';
import 'play.dart';
import 'podium.dart';
import 'reveal.dart';
import 'scores.dart';
import 'vote.dart';

/// Le plateau : affiche l'étape décidée par le serveur, et survit aux coupures.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.room});
  final RoomClient room;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final Session _session = context.readSession;
  RoomClient get room => widget.room;

  final _subs = <StreamSubscription<Object?>>[];
  String _key = '';
  int _said = -1;
  Phase? _phase;

  /// Une micro-coupure ne mérite pas d'écran : on attend un peu avant d'en parler.
  Timer? _lostTimer;
  bool _showLost = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    room.addListener(_changed);
    _subs.add(room.notices.listen(_notice));
    if (Fx.available) unawaited(WakelockPlus.enable().catchError((_) {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    room.removeListener(_changed);
    for (final s in _subs) {
      s.cancel();
    }
    _lostTimer?.cancel();
    if (Fx.available) unawaited(WakelockPlus.disable().catchError((_) {}));
    Fx.music(null);
    Voice.stop();
    room.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) room.wake();
    if (state == AppLifecycleState.paused) Voice.stop();
  }

  void _notice(Notice n) {
    if (!mounted) return;
    if (n.code == 'paywall') {
      unawaited(_session.ensureAccount().catchError((_) {}));
      showPaywall(context);
      return;
    }
    toast(context, n.message, bad: true);
  }

  void _changed() {
    if (!mounted) return;
    final lost = room.link == Link.lost;
    if (lost && _lostTimer == null && !_showLost) {
      _lostTimer = Timer(const Duration(milliseconds: 900), () {
        _lostTimer = null;
        if (mounted && room.link == Link.lost) setState(() => _showLost = true);
      });
    } else if (!lost) {
      _lostTimer?.cancel();
      _lostTimer = null;
      if (_showLost) Fx.play(Sfx.pop);
      _showLost = false;
    }

    final s = room.state;
    if (room.link == Link.closed) {
      Fx.music(null);
      Voice.stop();
      if (room.ending?.code == 'left') {
        _session.leaveRoom();
        Navigator.of(context).popUntil((r) => r.isFirst);
        return;
      }
    } else if (s != null) {
      _direct(s);
    }
    setState(() {});
  }

  /// La régie son : jingles, musique et voix suivent le déroulé.
  void _direct(Snapshot s) {
    final speaker = _session.isSpeaker(s.isCreator);
    if (s.key != _key) {
      final first = _key.isEmpty;
      _key = s.key;
      final before = _phase;
      _phase = s.phase;
      // Les fenêtres ouvertes appartenaient à l'étape précédente.
      if (!first && before != s.phase && (s.phase == Phase.play || s.phase == Phase.intro)) Navigator.of(context).popUntil((r) => r is! PopupRoute);
      if (speaker) {
        Fx.music(switch (s.phase) {
          Phase.lobby || Phase.podium || Phase.finale => Music.lounge,
          Phase.play || Phase.vote => Music.sneaky,
          _ => null,
        });
      } else {
        Fx.music(null);
      }
      if (!first) {
        switch (s.phase) {
          case Phase.intro || Phase.announce:
            if (speaker) Fx.play(Sfx.jingle);
            Fx.buzz(Buzz.heavy);
          case Phase.judging:
            if (speaker && before != Phase.lobby) Fx.play(Sfx.drumroll);
          case Phase.play || Phase.vote:
            Fx.buzz(Buzz.medium);
          case Phase.podium:
            if (speaker) Fx.play(Sfx.fanfare);
            Fx.buzz(Buzz.success);
            unawaited(_session.ensureAccount().catchError((_) {}));
          default:
            break;
        }
      }
    }
    final say = s.say;
    if (say != null && say.id != _said) {
      final first = _said < 0;
      _said = say.id;
      if (speaker && _session.voice && (!first || s.phase == Phase.lobby)) Voice.say(s.settings.hostId, say.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = room.state;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (room.link == Link.closed || s == null) return _exit();
        askLeave(context, room);
      },
      child: room.link == Link.closed
          ? _Ending(room.ending!, onHome: _exit)
          : s == null
              ? _Tuning(room, onCancel: _exit)
              : Stack(fit: StackFit.expand, children: [
                  BarsWipe(
                    trigger: _act(s),
                    child: AnimatedSwitcher(
                      duration: context.calm ? Duration.zero : HMotion.base,
                      switchInCurve: HMotion.out,
                      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
                      child: KeyedSubtree(key: ValueKey(_sceneKey(s)), child: _scene(s)),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: Stack(fit: StackFit.expand, children: [ReactionLayer(room), if (s.pausedUntil != null) _Paused(s, room), if (_showLost) const _Lost()]),
                  ),
                ]),
    );
  }

  void _exit() {
    room.removeListener(_changed);
    _session.leaveRoom();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Les barres ne passent qu'aux grands changements : générique, manche, podium.
  static Object _act(Snapshot s) => switch (s.phase) {
        Phase.lobby => 'lobby',
        Phase.intro => 'intro',
        Phase.podium => 'podium',
        Phase.finale => 'finale',
        Phase.scores => 'scores${s.round?.index}',
        Phase.judging when s.round == null => 'intro',
        _ => 'round${s.round?.index}',
      };

  static String _sceneKey(Snapshot s) => s.phase == Phase.lobby ? 'lobby' : s.phase == Phase.judging ? 'judging${s.round?.index}' : '${s.phase.name}${s.key}';

  Widget _scene(Snapshot s) => switch (s.phase) {
        Phase.lobby => LobbyScene(s, room),
        Phase.intro => IntroScene(s, room),
        Phase.announce => AnnounceScene(s, room),
        Phase.play => PlayScene(s, room),
        Phase.judging => JudgingScene(s, room),
        Phase.vote => VoteScene(s, room),
        Phase.reveal => RevealScene(s, room),
        Phase.scores => ScoresScene(s, room),
        Phase.finale => FinaleScene(s, room),
        Phase.podium => PodiumScene(s, room),
      };
}

// --- États de la liaison ---------------------------------------------------------------

class _Tuning extends StatefulWidget {
  const _Tuning(this.room, {required this.onCancel});
  final RoomClient room;
  final VoidCallback onCancel;

  @override
  State<_Tuning> createState() => _TuningState();
}

class _TuningState extends State<_Tuning> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 5), () => setState(() => _slow = true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 120, child: MireBars(height: 120, live: true, radius: 10)),
            const SizedBox(height: 28),
            Text('On allume les projecteurs', textAlign: TextAlign.center, style: HType.show(24, color: context.c.text)),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: HMotion.base,
              child: Text(
                _slow ? 'Ça traîne. Vérifie ta connexion, on continue d’essayer.' : 'Salon ${widget.room.code}',
                key: ValueKey(_slow), textAlign: TextAlign.center, style: HType.text(16.5, weight: 600, color: context.c.soft),
              ),
            ),
            if (_slow) ...[const SizedBox(height: 24), ShowButton('Annuler', kind: ShowButtonKind.plain, onTap: widget.onCancel)],
          ]),
        ),
      );
}

class _Lost extends StatelessWidget {
  const _Lost();

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: ColoredBox(
          color: Mire.ink.withValues(alpha: 0.88),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(34),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Art.plug(size: 128)),
                  const SizedBox(height: 18),
                  Text('Perte du signal', textAlign: TextAlign.center, style: HType.show(28, color: Mire.chalk)),
                  const SizedBox(height: 10),
                  Text('On te reconnecte. Ta place et tes points sont gardés au chaud.', textAlign: TextAlign.center, style: HType.text(16.5, weight: 600, color: const Color(0xFFCFC5EE))),
                  const SizedBox(height: 24),
                  const SizedBox(height: 44, child: MireBars(height: 44, live: true, radius: 6)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Paused extends StatelessWidget {
  const _Paused(this.s, this.room);
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Mire.ink.withValues(alpha: 0.9),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: HostFigure(s.settings.hostId, size: 150, mood: HostMood.choque)),
                    const SizedBox(height: 18),
                    Text('Il n’y a plus que toi', textAlign: TextAlign.center, style: HType.show(26, color: Mire.chalk)),
                    const SizedBox(height: 10),
                    StreamBuilder(
                      stream: Stream<void>.periodic(const Duration(seconds: 1)),
                      builder: (context, _) {
                        final left = Duration(milliseconds: (s.pausedUntil! - room.serverNow.millisecondsSinceEpoch).clamp(0, 600000));
                        final text = '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
                        return Text('L’émission reprend dès que quelqu’un revient. On garde le plateau encore $text.', textAlign: TextAlign.center, style: HType.text(16.5, weight: 600, color: const Color(0xFFCFC5EE)));
                      },
                    ),
                    const SizedBox(height: 20),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, children: [for (final p in s.players) PlayerAvatar(p.avatar, size: 54, mood: p.connected ? AvatarMood.sad : AvatarMood.asleep)]),
                    const SizedBox(height: 24),
                    ShowButton('Quitter', color: Mire.chalk, onTap: () => askLeave(context, room)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Ending extends StatelessWidget {
  const _Ending(this.why, {required this.onHome});
  final Notice why;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final (title, mood) = switch (why.code) {
      'kicked' => ('Coupé au montage', HostMood.colere),
      'full' => ('C’est complet', HostMood.choque),
      'version' => ('Nouvelle saison !', HostMood.fier),
      'replaced' => ('Un clone est apparu', HostMood.choque),
      'not_found' => ('Personne à cette adresse', HostMood.moqueur),
      _ => ('Fin de l’antenne', HostMood.neutre),
    };
    return Stage(
      footer: ShowButton('Revenir à l’accueil', onTap: onHome),
      child: FillScroll(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Appear(child: HostFigure('victor', size: 210, mood: mood)),
          const SizedBox(height: 22),
          Text(title, textAlign: TextAlign.center, style: HType.show(30, color: context.c.text)),
          const SizedBox(height: 12),
          Text(why.message, textAlign: TextAlign.center, style: HType.text(17.5, weight: 600, color: context.c.soft)),
        ]),
      ),
    );
  }
}
