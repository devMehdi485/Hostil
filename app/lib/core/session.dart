import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/avatar.dart';
import 'api.dart';
import 'fx.dart';
import 'models.dart';
import 'purchases.dart';
import 'room_client.dart';

enum SpeakerMode { auto, on, off }

/// Ce que l'app sait de son joueur : identité, profil, réglages, droits, partie en cours.
class Session extends ChangeNotifier {
  Session(this._prefs, {Api? api}) : api = api ?? Api(Uri.parse(_prefs.getString('server') ?? defaultServer)) {
    this.api.token = _prefs.getString('token');
    name = _prefs.getString('name') ?? '';
    final saved = _prefs.getString('avatar');
    avatar = saved == null ? Avatar.random() : Avatar.fromJson(jsonDecode(saved) as Json);
    onboarded = _prefs.getBool('onboarded') ?? false;
    theme = ThemeMode.values.byName(_prefs.getString('theme') ?? 'system');
    speaker = SpeakerMode.values.byName(_prefs.getString('speaker') ?? 'auto');
    calm = _prefs.getBool('calm') ?? false;
    lastRoom = _prefs.getString('room');
    Fx.sounds = _prefs.getBool('sounds') ?? true;
    Fx.haptics = _prefs.getBool('haptics') ?? true;
    Fx.musicLevel = _prefs.getDouble('music') ?? 0.5;
    voice = _prefs.getBool('voice') ?? true;
    purchases = Purchases(_redeem);
  }

  /// Fixée à la compilation : `--dart-define=SERVER_URL=https://…`
  static const defaultServer = String.fromEnvironment('SERVER_URL', defaultValue: 'http://10.0.2.2:8080');

  static Future<Session> load() async => Session(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  final Api api;
  late final Purchases purchases;

  late String name;
  late Avatar avatar;
  late bool onboarded, calm, voice;
  late ThemeMode theme;
  late SpeakerMode speaker;
  String? lastRoom;
  Account account = const Account();
  bool accountKnown = false;

  bool owns({String? pack, String? host}) => (pack == null || packIsFree(pack) || account.packs.contains(pack)) && (host == null || host == 'victor' || account.hosts.contains(host));
  static bool packIsFree(String id) => id == 'grand_mix';

  // --- Identité ---------------------------------------------------------------

  Future<void>? _registering;

  /// Garantit une identité valide auprès du serveur.
  Future<void> ensureAccount({bool renew = false}) {
    return _registering ??= () async {
      try {
        if (api.token != null && !renew) {
          try {
            account = await api.me();
            accountKnown = true;
            notifyListeners();
            return;
          } on ApiError catch (e) {
            if (e.code != 'auth') rethrow;
          }
        }
        api.token = null;
        final r = await api.register();
        account = r.account;
        accountKnown = true;
        await _prefs.setString('token', r.token);
        notifyListeners();
      } finally {
        _registering = null;
      }
    }();
  }

  Timer? _retry;
  int _failures = 0;

  /// Compte à jour et boutique ouverte. Si le serveur ne répond pas, on réessaie tout seul, de moins en moins souvent.
  Future<void> sync() async {
    _retry?.cancel();
    try {
      await ensureAccount();
      _failures = 0;
      if (!purchases.ready) await purchases.init();
    } on ApiError {
      if (_disposed) return;
      _retry = Timer(Duration(seconds: math.min(30, 3 << math.min(_failures++, 4))), sync);
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    super.dispose();
  }

  Future<String> _redeem(String productId, String token) async {
    await ensureAccount();
    final r = await api.redeem(productId, token);
    if (r.account != null) {
      account = r.account!;
      notifyListeners();
    }
    return r.result;
  }

  // --- Parties ------------------------------------------------------------------

  Future<RoomClient> createRoom(RoomSettings s) async {
    await ensureAccount();
    return _enter(await api.createRoom(s));
  }

  Future<RoomClient> joinRoom(String code) async {
    await ensureAccount();
    await api.checkRoom(code);
    return _enter(code);
  }

  RoomClient _enter(String code) {
    _setRoom(code);
    final client = RoomClient(
      uri: api.socket, token: api.token!, code: code, name: name, avatar: avatar,
      renewToken: () async {
        await ensureAccount(renew: true);
        return api.token!;
      },
    );
    unawaited(client.connect());
    return client;
  }

  void _setRoom(String? code) {
    lastRoom = code;
    code == null ? _prefs.remove('room') : _prefs.setString('room', code);
  }

  void leaveRoom() {
    _setRoom(null);
    notifyListeners();
    unawaited(sync());
  }

  // --- Profil et réglages ---------------------------------------------------------

  void saveProfile(String n, Avatar a) {
    name = n.trim();
    avatar = a;
    _prefs
      ..setString('name', name)
      ..setString('avatar', jsonEncode(a.toJson()));
    notifyListeners();
  }

  void finishOnboarding() {
    onboarded = true;
    _prefs.setBool('onboarded', true);
    notifyListeners();
    if (!accountKnown) unawaited(sync());
  }

  void update({ThemeMode? theme, SpeakerMode? speaker, bool? calm, bool? voice, bool? sounds, bool? haptics, double? music}) {
    if (theme != null) _prefs.setString('theme', (this.theme = theme).name);
    if (speaker != null) _prefs.setString('speaker', (this.speaker = speaker).name);
    if (calm != null) _prefs.setBool('calm', this.calm = calm);
    if (voice != null) _prefs.setBool('voice', this.voice = voice);
    if (sounds != null) _prefs.setBool('sounds', Fx.sounds = sounds);
    if (haptics != null) _prefs.setBool('haptics', Fx.haptics = haptics);
    if (music != null) {
      _prefs.setDouble('music', music);
      Fx.setMusicLevel(music);
    }
    notifyListeners();
  }

  /// Ce téléphone diffuse-t-il la musique et la voix ? Un seul suffit dans une pièce.
  bool isSpeaker(bool isCreator) => switch (speaker) { SpeakerMode.on => true, SpeakerMode.off => false, SpeakerMode.auto => isCreator };

  String get server => api.base.toString();

  Future<void> setServer(String url) async {
    api
      ..base = Uri.parse(url)
      ..token = null;
    await _prefs.setString('server', url);
    await _prefs.remove('token');
    accountKnown = false;
    await ensureAccount();
  }

  Future<void> deleteEverything() async {
    if (api.token != null) {
      try {
        await api.deleteMe();
      } on ApiError catch (e) {
        if (e.code != 'auth') rethrow;
      }
    }
    await _prefs.clear();
    api.token = null;
    name = '';
    avatar = Avatar.random();
    onboarded = false;
    lastRoom = null;
    account = const Account();
    accountKnown = false;
    notifyListeners();
  }
}

class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child}) : super(notifier: session);

  static Session of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;
  static Session read(BuildContext context) => context.getInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}

extension SessionContext on BuildContext {
  Session get session => SessionScope.of(this);
  Session get readSession => SessionScope.read(this);
}
