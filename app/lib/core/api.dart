import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ApiError implements Exception {
  const ApiError(this.code, this.message);
  final String code, message;

  static const offline = ApiError('offline', 'Pas de réseau. L’animateur s’impatiente.');

  @override
  String toString() => message;
}

class Account {
  const Account({this.freeGame = true, this.packs = const {}, this.hosts = const {}, this.unlimited = false, this.passUntil = 0});

  Account.fromJson(Json j)
      : freeGame = j['freeGame'] as bool,
        packs = {...((j['entitlements'] as Json)['packs'] as List).cast<String>()},
        hosts = {...((j['entitlements'] as Json)['hosts'] as List).cast<String>()},
        unlimited = (j['entitlements'] as Json)['unlimited'] as bool,
        passUntil = (j['entitlements'] as Json)['passUntil'] as int;

  final bool freeGame, unlimited;
  final Set<String> packs, hosts;
  final int passUntil;

  bool get passActive => passUntil > DateTime.now().millisecondsSinceEpoch;
  bool get canCreate => unlimited || passActive || freeGame;
}

class Api {
  Api(this.base, {this.token, http.Client? client}) : _client = client ?? http.Client();

  Uri base;
  String? token;
  final http.Client _client;

  Uri get socket => base.replace(scheme: base.scheme == 'https' ? 'wss' : 'ws', path: '/ws');
  Uri page(String path) => base.replace(path: '/$path');

  Future<Json> _call(String method, String path, [Object? body]) async {
    final request = http.Request(method, base.replace(path: path))..headers['content-type'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);
    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 12)));
    } on Exception {
      throw ApiError.offline;
    }
    Json json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    } on Object {
      throw const ApiError('server', 'La régie a un souci. Réessaie dans un instant.');
    }
    if (response.statusCode >= 400 && !json.containsKey('result')) {
      throw ApiError(json['code'] as String? ?? 'server', json['message'] as String? ?? 'La régie a un souci.');
    }
    return json;
  }

  Future<({String id, String token, Account account})> register() async {
    final j = await _call('POST', '/v1/players');
    token = j['token'] as String;
    return (id: j['playerId'] as String, token: token!, account: Account.fromJson(j));
  }

  Future<Account> me() async => Account.fromJson(await _call('GET', '/v1/me'));
  Future<void> deleteMe() => _call('DELETE', '/v1/me');
  Future<String> createRoom(RoomSettings s) async => (await _call('POST', '/v1/rooms', s.toJson()))['code'] as String;
  Future<void> checkRoom(String code) => _call('GET', '/v1/rooms/$code');

  Future<({String result, Account? account})> redeem(String productId, String purchaseToken) async {
    final j = await _call('POST', '/v1/purchases', {'productId': productId, 'token': purchaseToken});
    return (result: j['result'] as String, account: j.containsKey('entitlements') ? Account.fromJson(j) : null);
  }

  Future<void> report({required String room, required bool ai, required String content, required String reason}) =>
      _call('POST', '/v1/reports', {'room': room, 'kind': ai ? 'ia' : 'joueur', 'content': content.length > 600 ? content.substring(0, 600) : content, 'reason': reason});
}
