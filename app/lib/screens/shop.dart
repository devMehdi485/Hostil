import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/purchases.dart';
import '../core/session.dart';
import '../core/voice.dart';
import '../design/art.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'nav.dart';

/// Écoute les achats : message, confettis et fanfare, où que l'on soit dans l'app.
class PurchaseListener extends StatefulWidget {
  const PurchaseListener({super.key, required this.child, required this.navigator});
  final Widget child;
  final GlobalKey<NavigatorState> navigator;

  @override
  State<PurchaseListener> createState() => _PurchaseListenerState();
}

class _PurchaseListenerState extends State<PurchaseListener> {
  StreamSubscription<Object?>? _sub;
  int _burst = 0;

  @override
  void initState() {
    super.initState();
    _sub = SessionScope.read(context).purchases.messages.listen((m) {
      final context = widget.navigator.currentState?.overlay?.context;
      if (context == null || !context.mounted) return;
      toast(context, m.text, bad: !m.ok);
      if (m.productId != null) {
        Fx.play(Sfx.unlock);
        Fx.buzz(Buzz.success);
        setState(() => _burst++);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Confetti(burst: _burst, child: widget.child);
}

bool _owned(Session s, String id) => switch (id) {
      Products.pass => s.account.passActive || s.account.unlimited,
      Products.unlimited => s.account.unlimited,
      Products.everything => s.account.unlimited && packs.every((p) => s.owns(pack: p.id)) && hosts.every((h) => s.owns(host: h.id)),
      _ when id.startsWith('host_') => s.owns(host: id.substring(5)),
      _ => s.owns(pack: id),
    };

/// Bouton d'achat : prix, attente de Google Play, ou « à toi ».
class BuyButton extends StatelessWidget {
  const BuyButton(this.id, {super.key, this.small = false, this.color, this.label});
  final String id;
  final bool small;
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return ListenableBuilder(
      listenable: s.purchases,
      builder: (context, _) {
        final p = s.purchases, mine = _owned(s, id);
        final busy = p.busyProduct == id && p.state != BuyState.idle;
        final kind = small ? ShowButtonKind.small : ShowButtonKind.primary;
        if (mine) return ShowButton(id == Products.pass ? 'Actif' : 'À toi', kind: kind, icon: Glyph.check);
        return ShowButton(label == null ? p.price(id) : '$label · ${p.price(id)}', kind: kind, busy: busy, color: color ?? Mire.yellow, onTap: () => p.buy(id));
      },
    );
  }
}

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return Stage(
      safeBottom: false,
      child: Column(children: [
        const TopBar('La boutique'),
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(HSpace.gutter, 6, HSpace.gutter, 24 + MediaQuery.viewPaddingOf(context).bottom), children: [
            const Appear(child: _Everything()),
            const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, (id, name, text, art)) in [
                  (Products.pass, 'Pass du soir', 'Parties à volonté pendant 24 h.', Art.pass(size: 66)),
                  (Products.unlimited, 'Illimité', 'Parties à volonté, pour toujours.', Art.endless(size: 66)),
                ].indexed) ...[
                  if (i == 1) const SizedBox(width: 12),
                  Expanded(
                    child: Appear(
                      delay: 60 + i * 60,
                      child: Block(
                        padding: const EdgeInsets.all(14),
                        child: Column(children: [
                          art,
                          const SizedBox(height: 6),
                          FitText(name, style: HType.show(17, color: context.c.text)),
                          const SizedBox(height: 4),
                          Text(text, textAlign: TextAlign.center, style: HType.text(14.5, weight: 550, color: context.c.soft)),
                          const Spacer(),
                          const SizedBox(height: 10),
                          BuyButton(id, small: true),
                        ]),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            _title(context, 'Les packs'),
            for (final (i, p) in packs.where((p) => !p.free).indexed)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Appear(delay: 120 + i * 50, child: _PackRow(p))),
            _title(context, 'Les animateurs'),
            for (final h in hosts.where((h) => !h.free)) Padding(padding: const EdgeInsets.only(bottom: 12), child: _HostRow(h)),
            const SizedBox(height: 10),
            Text(
              'Une partie par jour est offerte à la personne qui crée le salon. Rejoindre est toujours gratuit, et une seule personne a besoin du pack pour que tout le monde en profite.',
              textAlign: TextAlign.center,
              style: HType.text(14.5, color: context.c.soft),
            ),
            const SizedBox(height: 14),
            ShowButton('Restaurer mes achats', kind: ShowButtonKind.plain, icon: Glyph.restore, onTap: s.purchases.restore),
          ]),
        ),
      ]),
    );
  }

  Widget _title(BuildContext context, String t) => Padding(padding: const EdgeInsets.only(top: 26, bottom: 12), child: Text(t, style: HType.show(20, color: context.c.text)));
}

class _Everything extends StatelessWidget {
  const _Everything();

  @override
  Widget build(BuildContext context) => Block(
        color: const Color(0xFF6A3FD6),
        radius: HRadius.l,
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HRadius.l),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, box) {
              final size = (box.maxWidth / 3.1).clamp(90.0, 170.0);
              return SizedBox(
                height: size * 1.12,
                child: Stack(clipBehavior: Clip.none, children: [
                  for (final (i, h) in hosts.indexed)
                    Positioned(left: (box.maxWidth - size) * i / 3, bottom: 0, child: HostFigure(h.id, size: size, mood: const [HostMood.fier, HostMood.moqueur, HostMood.neutre, HostMood.moqueur][i])),
                ]),
              );
            }),
            const MireBars(height: 8, radius: 0),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('La Totale', style: HType.show(28, color: Mire.chalk)),
                const SizedBox(height: 4),
                Text('Tous les packs, tous les animateurs, parties illimitées. Un seul achat, à vie.', style: HType.text(16, weight: 600, color: Mire.chalk)),
                const SizedBox(height: 14),
                const BuyButton(Products.everything, label: 'Tout prendre'),
              ]),
            ),
          ]),
        ),
      );
}

class _PackRow extends StatelessWidget {
  const _PackRow(this.p);
  final PackInfo p;

  @override
  Widget build(BuildContext context) {
    final on = Mire.on(p.color);
    return TapBlock(
      onTap: () => showProduct(context, p.id),
      label: '${p.name}. ${p.pitch}',
      color: p.color,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Art.pack(p.icon, size: 74),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FitText(p.name, align: Alignment.centerLeft, style: HType.show(19, color: on)),
            const SizedBox(height: 3),
            Text(p.pitch, style: HType.text(15, weight: 600, color: on)),
          ]),
        ),
        const SizedBox(width: 10),
        _PriceTag(p.id),
      ]),
    );
  }
}

class _HostRow extends StatelessWidget {
  const _HostRow(this.h);
  final HostInfo h;

  @override
  Widget build(BuildContext context) {
    final on = Mire.on(h.color);
    return TapBlock(
      onTap: () => showProduct(context, h.productId),
      label: '${h.name}. ${h.role}',
      color: h.color,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(HRadius.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Padding(padding: const EdgeInsets.only(top: 14, left: 4), child: HostFigure(h.id, size: 92, mood: HostMood.moqueur)),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FitText(h.name, align: Alignment.centerLeft, style: HType.show(18, color: on)),
                const SizedBox(height: 3),
                Text(h.role, style: HType.text(15, weight: 600, color: on)),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Padding(padding: const EdgeInsets.only(right: 14, bottom: 30), child: _PriceTag(h.productId)),
        ]),
      ),
    );
  }
}

class _PriceTag extends StatelessWidget {
  const _PriceTag(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = context.session, mine = _owned(s, id);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(12)),
      child: mine ? const GlyphIcon(Glyph.check, size: 18, color: Mire.green) : ListenableBuilder(listenable: s.purchases, builder: (context, _) => Text(s.purchases.price(id), style: HType.show(14, color: Mire.chalk))),
    );
  }
}

/// Fiche d'un pack ou d'un animateur, avec un avant-goût.
Future<void> showProduct(BuildContext context, String id) {
  if (id.startsWith('host_')) {
    final h = hostOf(id.substring(5));
    return showSheet<void>(context, (context) => _HostSheet(h)).whenComplete(Voice.stop);
  }
  final p = packOf(id);
  return showSheet<void>(
    context,
    (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Block(color: p.color, padding: const EdgeInsets.symmetric(vertical: 18), child: Center(child: Art.pack(p.icon, size: 130))),
      const SizedBox(height: 18),
      Text(p.name, style: HType.show(26, color: context.c.text)),
      const SizedBox(height: 6),
      Text('${p.pitch} Tout le salon en profite, à chaque partie que tu crées.', style: HType.text(16.5, weight: 550, color: context.c.soft)),
      const SizedBox(height: 16),
      Text('Un avant-goût', style: HType.text(15, weight: 750, color: context.c.text)),
      const SizedBox(height: 8),
      Block(color: context.c.field, edge: context.c.cardEdge, child: Text('« ${p.sample} »', style: HType.text(18, weight: 700, color: context.c.text))),
      const SizedBox(height: 20),
      BuyButton(p.id, label: 'Débloquer'),
    ]),
  );
}

class _HostSheet extends StatefulWidget {
  const _HostSheet(this.h);
  final HostInfo h;

  @override
  State<_HostSheet> createState() => _HostSheetState();
}

class _HostSheetState extends State<_HostSheet> {
  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Block(
        color: h.color,
        padding: const EdgeInsets.only(top: 20),
        child: ClipRect(child: Center(child: ValueListenableBuilder(valueListenable: Voice.speaking, builder: (context, on, _) => HostFigure(h.id, size: 170, mood: HostMood.moqueur, talking: on)))),
      ),
      const SizedBox(height: 18),
      Text(h.name, style: HType.show(26, color: context.c.text)),
      const SizedBox(height: 4),
      Text(h.role, style: HType.text(16.5, weight: 600, color: context.c.soft)),
      const SizedBox(height: 14),
      Block(color: context.c.field, edge: context.c.cardEdge, child: Text('« ${h.quote} »', style: HType.text(18, weight: 700, color: context.c.text))),
      const SizedBox(height: 14),
      ShowButton('Écouter sa voix', kind: ShowButtonKind.plain, icon: Glyph.voice, onTap: () => Voice.say(h.id, h.quote)),
      const SizedBox(height: 10),
      BuyButton(h.productId, label: 'Débloquer'),
    ]);
  }
}

/// La partie gratuite du jour est jouée : trois façons de continuer, dont une gratuite.
Future<void> showPaywall(BuildContext context) => showSheet<void>(
      context,
      (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const HostTalk(hostId: 'victor', size: 96, mood: HostMood.choque, text: 'Déjà ? Vous en redemandez ? Je suis presque ému.'),
        const SizedBox(height: 8),
        Text('Ta partie gratuite du jour est jouée', style: HType.show(22, color: context.c.text)),
        const SizedBox(height: 8),
        Text('Elle revient demain à 6 h. En attendant, quelqu’un d’autre peut créer le salon avec la sienne : rejoindre est toujours gratuit.', style: HType.text(16, weight: 550, color: context.c.soft)),
        const SizedBox(height: 18),
        for (final (id, name, text, art) in [
          (Products.pass, 'Pass du soir', '24 h à volonté', Art.pass(size: 48)),
          (Products.unlimited, 'Illimité', 'À volonté, à vie', Art.endless(size: 48)),
          (Products.everything, 'La Totale', 'Illimité, packs et animateurs', Art.trophy(size: 48)),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Block(
              color: context.c.field,
              edge: context.c.cardEdge,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                art,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FitText(name, align: Alignment.centerLeft, style: HType.show(16, color: context.c.text)),
                    Text(text, style: HType.text(14.5, weight: 550, color: context.c.soft)),
                  ]),
                ),
                const SizedBox(width: 8),
                BuyButton(id, small: true),
              ]),
            ),
          ),
        const SizedBox(height: 4),
        ShowButton('Plus tard', kind: ShowButtonKind.plain, onTap: () => Navigator.pop(context)),
      ]),
    );
