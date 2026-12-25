import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'api.dart';
import 'catalog.dart';

enum BuyState { idle, working, pending }

/// Achats Google Play. Chaque reçu est vérifié par notre serveur avant de débloquer quoi que ce soit.
class Purchases extends ChangeNotifier {
  Purchases(this._redeem);

  /// Boutique factice pour tester sans Google Play : le serveur doit être en BILLING_MODE=test.
  static const fake = bool.fromEnvironment('FAKE_STORE');

  final Future<String> Function(String productId, String token) _redeem;
  final _prices = <String, ProductDetails>{};
  final _messages = StreamController<({bool ok, String text, String? productId})>.broadcast();
  Stream<({bool ok, String text, String? productId})> get messages => _messages.stream;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  String? busyProduct;
  BuyState state = BuyState.idle;
  bool ready = false;
  bool _restoring = false;
  int _restored = 0;

  Future<void> init() async {
    if (fake) {
      ready = true;
      notifyListeners();
      return;
    }
    if (kIsWeb) return;
    try {
      final store = InAppPurchase.instance;
      _sub ??= store.purchaseStream.listen(_onPurchases, onError: (_) => _done(false, 'Google Play a coupé la communication.'));
      if (!await store.isAvailable()) return;
      final found = await store.queryProductDetails(Products.all);
      for (final p in found.productDetails) {
        _prices[p.id] = p;
      }
      ready = _prices.isNotEmpty;
      notifyListeners();
      // Rattrape un achat payé dont la vérification avait échoué.
      unawaited(store.restorePurchases().catchError((_) {}));
    } catch (e) {
      debugPrint('Boutique indisponible : $e');
    }
  }

  String price(String id) => _prices[id]?.price ?? Products.priceOf(id);

  Future<void> buy(String id) async {
    if (state == BuyState.working) return;
    busyProduct = id;
    state = BuyState.working;
    notifyListeners();
    if (fake) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _verify(id, 'test-$id-${Random().nextInt(1 << 32)}');
      return;
    }
    final product = _prices[id];
    if (product == null) {
      await init();
      if (_prices[id] == null) return _done(false, 'La boutique Google Play est injoignable pour l’instant.');
    }
    try {
      final param = PurchaseParam(productDetails: _prices[id]!);
      final opened = id == Products.pass
          ? await InAppPurchase.instance.buyConsumable(purchaseParam: param, autoConsume: false)
          : await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
      if (!opened) _done(false, 'Google Play n’a pas ouvert le paiement.');
    } catch (_) {
      _done(false, 'Google Play n’a pas ouvert le paiement.');
    }
  }

  Future<void> restore() async {
    if (fake || kIsWeb) return _done(true, 'Rien à restaurer sur cette version de test.');
    _restoring = true;
    _restored = 0;
    state = BuyState.working;
    notifyListeners();
    try {
      await InAppPurchase.instance.restorePurchases();
      await Future<void>.delayed(const Duration(seconds: 3));
      _done(true, _restored > 0 ? 'Tes achats sont de retour.' : 'Aucun achat trouvé sur ce compte Google.');
    } catch (_) {
      _done(false, 'Impossible de joindre Google Play.');
    }
    _restoring = false;
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          state = BuyState.pending;
          notifyListeners();
        case PurchaseStatus.canceled:
          _done(false, '');
        case PurchaseStatus.error:
          _done(false, 'Le paiement n’a pas abouti. Rien n’a été débité.');
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          final ok = await _verify(p.productID, p.verificationData.serverVerificationData, quiet: p.status == PurchaseStatus.restored);
          if (ok && p.pendingCompletePurchase) {
            try {
              await InAppPurchase.instance.completePurchase(p);
            } catch (_) {
              // Le serveur a déjà accusé réception auprès de Google.
            }
          }
      }
    }
  }

  Future<bool> _verify(String id, String token, {bool quiet = false}) async {
    try {
      final result = await _redeem(id, token);
      final ok = result == 'granted' || result == 'already';
      if (quiet) {
        if (ok) _restored++;
        return ok;
      }
      _done(ok, switch (result) {
        'granted' || 'already' => 'Débloqué ! La soirée te remercie.',
        'pending' => 'Paiement en attente. Le contenu arrivera dès sa validation.',
        'spent' => 'Ce pass a déjà été utilisé.',
        'unavailable' => 'Paiement reçu, vérification en retard. Touche « Restaurer mes achats » dans un moment.',
        _ => 'Google n’a pas reconnu cet achat.',
      }, id);
      return ok;
    } on ApiError {
      if (!quiet) _done(false, 'Paiement reçu, mais pas de réseau. Touche « Restaurer mes achats » une fois en ligne.');
      return false;
    }
  }

  void _done(bool ok, String text, [String? id]) {
    if (_restoring && id != null) return;
    state = BuyState.idle;
    busyProduct = null;
    notifyListeners();
    if (text.isNotEmpty) _messages.add((ok: ok, text: text, productId: ok ? id : null));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _messages.close();
    super.dispose();
  }
}
