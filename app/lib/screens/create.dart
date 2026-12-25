import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../design/art.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../game/game_screen.dart';
import 'nav.dart';
import 'shop.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key});

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  RoomSettings _settings = const RoomSettings();
  bool _busy = false;

  Future<void> _open() async {
    final s = context.readSession;
    final pack = packOf(_settings.packId), host = hostOf(_settings.hostId);
    // Ce qui est verrouillé s'achète d'ici, sans perdre ses choix.
    if (!s.owns(pack: pack.id)) return showProduct(context, pack.id);
    if (!s.owns(host: host.id)) return showProduct(context, host.productId);
    if (s.accountKnown && !s.account.canCreate) return showPaywall(context);
    setState(() => _busy = true);
    try {
      final room = await s.createRoom(_settings);
      if (mounted) await enterStage<void>(context, GameScreen(room: room), replace: true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == 'paywall') return showPaywall(context);
      toast(context, e.message, bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    final pack = packOf(_settings.packId), host = hostOf(_settings.hostId);
    final locked = !s.owns(pack: pack.id) ? 'Débloquer ${pack.name}' : !s.owns(host: host.id) ? 'Débloquer ${host.name}' : null;
    return Stage(
      footer: ShowButton(locked ?? 'Ouvrir le plateau', busy: _busy, icon: locked == null ? null : Glyph.lock, color: locked == null ? Mire.red : Mire.yellow, onTap: _open),
      child: Column(children: [
        const TopBar('Ton émission'),
        Expanded(child: SettingsPicker(settings: _settings, onChanged: (v) => setState(() => _settings = v))),
      ]),
    );
  }
}

/// Choix de l'animateur, du thème et de la durée. Sert à la création et dans le salon.
class SettingsPicker extends StatelessWidget {
  const SettingsPicker({super.key, required this.settings, required this.onChanged, this.shrink = false});
  final RoomSettings settings;
  final ValueChanged<RoomSettings> onChanged;

  /// Vrai dans une feuille qui défile déjà.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final list = [
      _title(context, 'Qui anime ?'),
      SizedBox(
        height: 252,
        child: HostCarousel(selected: settings.hostId, onChanged: (id) => onChanged(settings.copyWith(hostId: id))),
      ),
      _title(context, 'De quoi on parle ?'),
      _PackStrip(selected: settings.packId, onChanged: (id) => onChanged(settings.copyWith(packId: id))),
      _title(context, 'Combien de temps ?'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: HSpace.gutter),
        child: Row(children: [
          for (final (short, name, time) in const [(true, 'Rapide', '10 min environ'), (false, 'Complète', '15 à 20 min')]) ...[
            Expanded(
              child: TapBlock(
                label: '$name, $time',
                selected: settings.short == short,
                onTap: () => onChanged(settings.copyWith(short: short)),
                color: settings.short == short ? Mire.yellow : null,
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
                child: Column(children: [
                  FitText(name, style: HType.show(18, color: settings.short == short ? Mire.ink : context.c.text)),
                  const SizedBox(height: 3),
                  FitText(time, style: HType.text(14.5, weight: 600, color: settings.short == short ? Mire.ink : context.c.soft)),
                ]),
              ),
            ),
            if (short) const SizedBox(width: 12),
          ],
        ]),
      ),
      const SizedBox(height: 18),
    ];
    return shrink ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: list) : ListView(padding: EdgeInsets.zero, children: list);
  }

  Widget _title(BuildContext context, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(HSpace.gutter, 14, HSpace.gutter, 10),
        child: Text(t, style: HType.show(18, color: context.c.text)),
      );
}

class HostCarousel extends StatefulWidget {
  const HostCarousel({super.key, required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  State<HostCarousel> createState() => _HostCarouselState();
}

class _HostCarouselState extends State<HostCarousel> {
  late final _pages = PageController(viewportFraction: 0.8, initialPage: hosts.indexWhere((h) => h.id == widget.selected).clamp(0, 9));

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return PageView.builder(
      controller: _pages,
      clipBehavior: Clip.none,
      itemCount: hosts.length,
      onPageChanged: (i) {
        Fx.play(Sfx.pop, volume: 0.6);
        Fx.buzz(Buzz.light);
        widget.onChanged(hosts[i].id);
      },
      itemBuilder: (context, i) {
        final h = hosts[i], on = h.id == widget.selected;
        final slim = MediaQuery.sizeOf(context).width < 350;
        return AnimatedScale(
          scale: on ? 1 : 0.92,
          duration: HMotion.base,
          curve: HMotion.pop,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: TapBlock(
              label: '${h.name}, ${h.role}',
              selected: on,
              sound: on ? Sfx.tap : null,
              onTap: () => _pages.animateToPage(i, duration: HMotion.base, curve: HMotion.out),
              color: h.color,
              radius: HRadius.l,
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(HRadius.l),
                child: Stack(children: [
                  Positioned(left: -14, bottom: 0, child: HostFigure(h.id, size: slim ? 134 : 158, mood: on ? HostMood.moqueur : HostMood.neutre, still: !on)),
                  Positioned(
                    left: 16, right: 16, top: 14,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FitText(h.name, align: Alignment.centerLeft, style: HType.show(21, color: Mire.on(h.color))),
                      const SizedBox(height: 2),
                      FitText(h.role, align: Alignment.centerLeft, style: HType.text(14, weight: 700, color: Mire.on(h.color))),
                    ]),
                  ),
                  Positioned(
                    left: slim ? 114 : 136, right: 14, bottom: 20,
                    child: Text('« ${h.quote} »', textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1), maxLines: 7, overflow: TextOverflow.ellipsis, style: HType.text(slim ? 13 : 14.5, weight: 600, color: Mire.on(h.color))),
                  ),
                  if (!s.owns(host: h.id)) const Positioned(right: 12, top: 12, child: LockBadge()),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class LockBadge extends StatelessWidget {
  const LockBadge({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(size * 0.34)),
        child: Center(child: GlyphIcon(Glyph.lock, size: size * 0.56, color: Mire.yellow)),
      );
}

class _PackStrip extends StatelessWidget {
  const _PackStrip({required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    final current = packOf(selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 146,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: HSpace.gutter),
          itemCount: packs.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final p = packs[i], on = p.id == selected;
            return AnimatedScale(
              scale: on ? 1.0 : 0.94,
              duration: HMotion.base,
              curve: HMotion.pop,
              child: TapBlock(
                label: '${p.name}. ${p.pitch}',
                selected: on,
                sound: Sfx.pop,
                onTap: () => onChanged(p.id),
                color: p.color,
                border: on ? (context.c.dark ? Mire.chalk : Mire.ink) : null,
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  width: 104,
                  child: Stack(children: [
                    Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Center(child: Art.pack(p.icon, size: 80)),
                      FitText(p.name, style: HType.show(15, color: Mire.on(p.color))),
                    ]),
                    if (!s.owns(pack: p.id)) const Positioned(right: -2, top: -2, child: LockBadge(size: 28)),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(HSpace.gutter, 10, HSpace.gutter, 0),
        child: AnimatedSwitcher(
          duration: HMotion.base,
          child: SizedBox(key: ValueKey(current.id), width: double.infinity, child: Text(current.pitch, style: HType.text(16, weight: 600, color: context.c.soft))),
        ),
      ),
    ]);
  }
}
