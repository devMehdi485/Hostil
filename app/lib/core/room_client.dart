import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../design/avatar.dart';
import 'models.dart';

enum Link { connecting, online, lost, closed }

typedef Notice = ({String code, String message});

/// La liaison avec le salon. Elle se rétablit toute seule tant que la partie existe.
class RoomClient extends ChangeNotifier {
  RoomClient({required this.uri, required this.token, required this.code, required this.name, required this.avatar, this.renewToken, WebSocketChannel Function(Uri)? connector})
      : _connector = connector ?? WebSocketChannel.connect;

  static const protocol = 1;

  final Uri uri;
  final String code;
  String token, name;
  Avatar avatar;

  /// Redemande une identité si le serveur ne reconnaît plus la nôtre.
  final Future<String> Function()? renewToken;
  final WebSocketChannel Function(Uri) _connector;

  Link link = Link.connecting;
  Snapshot? state;

  /// Raison de fermeture définitive, à montrer au joueur.
  Notice? ending;

  final _notices = StreamController<Notice>.broadcast();
  final _reactions = StreamController<({String from, int emoji})>.broadcast();
  Stream<Notice> get notices => _notices.stream;
  Stream<({String from, int emoji})> get reactions => _reactions.stream;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry, _pulse;
  int _attempt = 0, _generation = 0;
  bool _renewed = false, _disposed = false;
  DateTime _lastHeard = DateTime.now();
  DateTime? _pingSent;

  /// Écart entre l'horloge du serveur et la nôtre, pour que les chronos coïncident.
  int _offset = 0;
  int _bestTrip = 1 << 30;

  DateTime get serverNow => DateTime.now().add(Duration(milliseconds: _offset));

  /// Temps restant dans l'étape en cours.
  Duration? get remaining {
    final d = state?.deadline;
    if (d == null) return null;
    final ms = d - serverNow.millisecondsSinceEpoch;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  Future<void> connect() async {
    if (_disposed || link == Link.closed) return;
    final generation = ++_generation;
    _retry?.cancel();
    _dropChannel();
    try {
      final channel = _connector(uri);
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 8));
      if (generation != _generation || _disposed) {
        unawaited(channel.sink.close());
        return;
      }
      _lastHeard = DateTime.now();
      _sub = channel.stream.listen((m) => _receive(m as String), onDone: () => _broken(generation), onError: (_) => _broken(generation));
      _send({'t': 'hello', 'v': protocol, 'token': token, 'code': code, 'name': name, 'avatar': avatar.toJson()});
      _pulse?.cancel();
      _pulse = Timer.periodic(const Duration(seconds: 4), (_) => _beat(generation));
    } on Object {
      _broken(generation);
    }
  }

  void _beat(int generation) {
    if (DateTime.now().difference(_lastHeard) > const Duration(seconds: 11)) return _broken(generation);
    _pingSent = DateTime.now();
    _send({'t': 'ping'});
  }

  void _broken(int generation) {
    if (generation != _generation || _disposed || link == Link.closed) return;
    _pulse?.cancel();
    _dropChannel();
    link = state == null ? Link.connecting : Link.lost;
    notifyListeners();
    final waits = [400, 900, 1600, 2600, 4000, 5000];
    _retry?.cancel();
    _retry = Timer(Duration(milliseconds: waits[_attempt.clamp(0, waits.length - 1)]), connect);
    _attempt++;
  }

  /// À appeler au retour de l'app au premier plan : inutile d'attendre le prochain essai.
  void wake() {
    if (link == Link.closed || _disposed) return;
    if (link != Link.online || DateTime.now().difference(_lastHeard) > const Duration(seconds: 6)) {
      _attempt = 0;
      unawaited(connect());
    }
  }

  void _dropChannel() {
    final sub = _sub, channel = _channel;
    _sub = null;
    _channel = null;
    unawaited(sub?.cancel());
    unawaited(channel?.sink.close().catchError((_) {}));
  }

  void _receive(String raw) {
    _lastHeard = DateTime.now();
    final j = jsonDecode(typo(raw)) as Json;
    switch (j['t']) {
      case 'welcome':
        _attempt = 0;
        _syncClock(j['now'] as int, 60);
      case 'state':
        state = Snapshot(j);
        link = Link.online;
        notifyListeners();
      case 'pong':
        if (_pingSent case final sent?) _syncClock(j['now'] as int, DateTime.now().difference(sent).inMilliseconds);
      case 'react':
        _reactions.add((from: j['from'] as String, emoji: j['emoji'] as int));
      case 'error':
        final n = (code: j['code'] as String, message: j['message'] as String);
        if (n.code == 'auth' && renewToken != null && !_renewed) {
          _renewed = true;
          // La fermeture qui suit ce refus ne doit pas relancer l'ancien jeton.
          final generation = ++_generation;
          _pulse?.cancel();
          renewToken!().then((t) {
            token = t;
            return connect();
          }).catchError((_) {
            _renewed = false;
            _broken(generation);
          });
        } else if (const {'version', 'auth', 'not_found', 'full'}.contains(n.code) || (n.code == 'name' && state == null)) {
          _close(state != null && n.code == 'not_found' ? (code: 'expired', message: 'La partie s’est terminée sans toi.') : n);
        } else if (n.code != 'rate' || state != null) {
          _notices.add(n);
        }
      case 'bye':
        final reason = j['reason'] as String;
        _close((
          code: reason,
          message: switch (reason) {
            'kicked' => 'La production t’a sorti du plateau.',
            'replaced' => 'Tu joues maintenant sur un autre téléphone.',
            'left' => '',
            _ => 'Le plateau est fermé. Tout le monde est rentré.',
          },
        ));
    }
  }

  void _syncClock(int server, int trip) {
    // On garde la mesure la plus rapide : c'est la moins faussée par le réseau.
    if (trip > _bestTrip + 40) return;
    _bestTrip = trip;
    _offset = server + trip ~/ 2 - DateTime.now().millisecondsSinceEpoch;
  }

  void _close(Notice why) {
    ending = why;
    link = Link.closed;
    _generation++;
    _pulse?.cancel();
    _retry?.cancel();
    _dropChannel();
    if (!_disposed) notifyListeners();
  }

  void _send(Json m) {
    try {
      _channel?.sink.add(jsonEncode(m));
    } on Object {
      // La coupure sera vue par le battement suivant.
    }
  }

  String get _key => state?.key ?? '';

  void updateProfile(String n, Avatar a) {
    name = n;
    avatar = a;
    _send({'t': 'profile', 'name': n, 'avatar': a.toJson()});
  }

  void updateSettings(RoomSettings s) => _send({'t': 'settings', ...s.toJson()});
  void start() => _send({'t': 'start'});
  void submitText(String text) => _send({'t': 'submit', 'key': _key, 'text': text});
  void submitChoice(String choice) => _send({'t': 'submit', 'key': _key, 'choice': choice});
  void submitDrawing(List<Stroke> s) => _send({'t': 'submit', 'key': _key, 'strokes': [for (final k in s) k.toJson()]});
  void vote(String option) => _send({'t': 'vote', 'key': _key, 'choice': option});
  void skip() => _send({'t': 'skip', 'key': _key});
  void react(int emoji) => _send({'t': 'react', 'emoji': emoji});
  void kick(String playerId) => _send({'t': 'kick', 'playerId': playerId});
  void replay() => _send({'t': 'replay'});

  void leave() {
    _send({'t': 'leave'});
    _close((code: 'left', message: ''));
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _pulse?.cancel();
    _retry?.cancel();
    _dropChannel();
    _notices.close();
    _reactions.close();
    super.dispose();
  }
}
