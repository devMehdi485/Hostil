import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/core/room_client.dart';
import 'package:hostil/design/avatar.dart';
import 'package:hostil/screens/join.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'support.dart';

/// Un faux serveur : garde ce que le client envoie, répond ce qu'on lui dit.
class Line extends StreamChannelMixin<dynamic> implements WebSocketChannel {
  final _in = StreamController<dynamic>();
  final _out = StreamController<dynamic>();
  final sent = <Json>[];
  final bool refused;

  Line({this.refused = false}) {
    _out.stream.listen((m) => sent.add(jsonDecode(m as String) as Json));
  }

  void say(Json m) => _in.add(jsonEncode(m));
  void cut() => _in.close();
  void state(String key) => say(fixtures(4)[key]!);

  @override
  Future<void> get ready => refused ? Future.error(StateError('réseau')) : Future.value();
  @override
  Stream<dynamic> get stream => _in.stream;
  @override
  WebSocketSink get sink => _Sink(_out.sink);
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
  @override
  String? get protocol => null;
}

class _Sink implements WebSocketSink {
  _Sink(this._s);
  final StreamSink<dynamic> _s;
  @override
  void add(dynamic data) => _s.add(data);
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) async {}
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
  @override
  Future<void> get done => Future.value();
}

void main() {
  late List<Line> lines;
  late RoomClient room;
  Line Function(int) make = (_) => Line();

  void run(void Function(FakeAsync) body, {Future<String> Function()? renew}) => fakeAsync((a) {
        lines = [];
        room = RoomClient(
          uri: Uri.parse('ws://test/ws'), token: 'jeton', code: 'RFKT', name: 'Léa', avatar: const Avatar(), renewToken: renew,
          connector: (_) {
            lines.add(make(lines.length));
            return lines.last;
          },
        );
        room.connect();
        a.flushMicrotasks();
        body(a);
        room.dispose();
        a.flushMicrotasks();
        make = (_) => Line();
      });

  test('se présente, puis passe en ligne au premier instantané', () => run((a) {
        expect(lines.single.sent.single, containsPair('t', 'hello'));
        expect(lines.single.sent.single, containsPair('token', 'jeton'));
        expect(room.link, Link.connecting);
        lines.single.state('lobby');
        a.flushMicrotasks();
        expect(room.link, Link.online);
        expect(room.state!.phase, Phase.lobby);
      }));

  test('après une coupure, garde l’écran, se reconnecte et reprend où en est la partie', () => run((a) {
        lines.single.state('play-punchline');
        a.flushMicrotasks();
        lines.single.cut();
        a.flushMicrotasks();
        expect(room.link, Link.lost);
        expect(room.state, isNotNull, reason: 'le joueur garde son écran');
        a.elapse(const Duration(seconds: 1));
        expect(lines, hasLength(2));
        expect(lines.last.sent.single, containsPair('token', 'jeton'));
        lines.last.state('scores');
        a.flushMicrotasks();
        expect(room.link, Link.online);
        expect(room.state!.phase, Phase.scores);
      }));

  test('insiste en espaçant les essais tant que le réseau manque', () {
    make = (i) => Line(refused: i > 0 && i < 6);
    run((a) {
      lines.single.state('lobby');
      a.flushMicrotasks();
      lines.single.cut();
      a.elapse(const Duration(seconds: 6));
      expect(lines.length, inInclusiveRange(4, 5));
      a.elapse(const Duration(seconds: 15));
      expect(lines, hasLength(7), reason: 'le septième essai aboutit, on s’arrête là');
      lines.last.state('lobby');
      a.flushMicrotasks();
      expect(room.link, Link.online);
    });
  });

  test('détecte une liaison morte qui ne se ferme pas', () => run((a) {
        lines.single.state('lobby');
        a.flushMicrotasks();
        // Le client mesure le silence avec l'horloge réelle : on vérifie qu'il sonde la ligne.
        a.elapse(const Duration(seconds: 9));
        expect(lines.single.sent.where((m) => m['t'] == 'ping'), hasLength(2));
      }));

  test('identité inconnue du serveur : en redemande une, une seule fois', () {
    var renewed = 0;
    run((a) {
      lines.single.say({'t': 'error', 'code': 'auth', 'message': ''});
      lines.single.cut();
      a.elapse(const Duration(seconds: 3));
      expect(renewed, 1);
      expect(lines, hasLength(2), reason: 'la fermeture ne relance pas l’ancien jeton');
      expect(lines.last.sent.single, containsPair('token', 'neuf'));
      lines.last.say({'t': 'error', 'code': 'auth', 'message': 'Non.'});
      a.elapse(const Duration(seconds: 10));
      expect(renewed, 1);
      expect(room.link, Link.closed);
    }, renew: () async {
      renewed++;
      await Future<void>.delayed(const Duration(seconds: 2));
      return 'neuf';
    });
  });

  test('exclu ou salon fermé : ne revient pas', () => run((a) {
        lines.single.state('lobby');
        lines.single.say({'t': 'bye', 'reason': 'kicked'});
        a.elapse(const Duration(minutes: 1));
        expect(room.link, Link.closed);
        expect(room.ending!.message, contains('sorti du plateau'));
        expect(lines, hasLength(1));
      }));

  test('salon disparu pendant la coupure : le dit clairement', () => run((a) {
        lines.single.state('scores');
        a.flushMicrotasks();
        lines.single.cut();
        a.elapse(const Duration(seconds: 1));
        lines.last.say({'t': 'error', 'code': 'not_found', 'message': ''});
        a.flushMicrotasks();
        expect(room.ending!.message, 'La partie s’est terminée sans toi.');
      }));

  test('les réponses portent la clé de l’étape en cours', () => run((a) {
        lines.single.state('play-quiz');
        a.flushMicrotasks();
        room.submitChoice('2');
        a.flushMicrotasks();
        expect(lines.single.sent.last, {'t': 'submit', 'key': room.state!.key, 'choice': '2'});
      }));

  test('code : accepte minuscules, espaces et lien d’invitation', () {
    expect(cleanCode('rf kt'), 'RFKT');
    expect(cleanCode('Viens : https://exemple.fr/j/BCDF maintenant'), 'BCDF');
    expect(cleanCode('a1rfktz'), 'RFKT');
  });

  test('typographie : ponctuation double insécable', () {
    expect(typo('Quoi ? « Rien »'), 'Quoi\u00a0? «\u00a0Rien\u00a0»');
  });
}
