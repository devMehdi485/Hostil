import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/core/api.dart';
import 'package:hostil/core/fx.dart';
import 'package:hostil/core/session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('se remet en ligne toute seule quand le serveur revient', () async {
    Fx.available = false;
    SharedPreferences.setMockInitialValues({'name': 'Léa'});
    final prefs = await SharedPreferences.getInstance();
    var online = false, calls = 0;
    final client = MockClient((r) async {
      calls++;
      if (!online) throw http.ClientException('hors ligne');
      return http.Response('{"playerId":"p","token":"t","freeGame":true,"entitlements":{"packs":[],"hosts":[],"unlimited":false,"passUntil":0}}', 200);
    });
    fakeAsync((time) {
      final session = Session(prefs, api: Api(Uri.parse('http://test'), client: client))..sync();
      time.elapse(const Duration(seconds: 10));
      expect(session.accountKnown, isFalse);
      expect(calls, 3); // Tout de suite, puis après 3 et 6 secondes.
      online = true;
      time.elapse(const Duration(seconds: 30));
      expect(session.accountKnown, isTrue);
      expect(calls, 4);
      session.dispose();
      expect(time.pendingTimers, isEmpty);
    });
  });
}
