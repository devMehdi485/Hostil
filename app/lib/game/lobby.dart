import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../core/session.dart';
import '../design/art.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../screens/create.dart';
import '../screens/home.dart';
import '../screens/shop.dart';
import 'hud.dart';

class LobbyScene extends StatelessWidget {
  const LobbyScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  Future<void> _share(BuildContext context) async {
    final link = context.readSession.api.page('j/${s.code}');
    try {
      await SharePlus.instance.share(ShareParams(text: 'Hostil t’attend en plateau. Code : ${s.code}\n$link', subject: 'Viens te faire juger'));
    } catch (_) {
      if (context.mounted) _copy(context);
    }
  }

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: s.code));
    toast(context, 'Code ${s.code} copié');
  }

  @override
  Widget build(BuildContext context) {
    final online = s.players.where((p) => p.connected).length;
    final missing = s.minPlayers - online;
    final creator = s.player(s.creatorId);
    return Stage(
      footer: s.isCreator ? ShowButton(missing > 0 ? 'Encore $missing joueur${missing > 1 ? 's' : ''}' : 'Lancer l’émission', icon: missing > 0 ? null : Glyph.play, sound: Sfx.submit, onTap: missing > 0 ? null : room.start) : _Waiting(missing > 0 ? 'Encore $missing joueur${missing > 1 ? 's' : ''} pour commencer' : '${creator?.name ?? 'La production'} lance quand tout le monde est là'),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(HSpace.gutter, 10, HSpace.gutter, 4),
            child: Row(
              children: [
                IconBlock(Glyph.close, label: 'Quitter le salon', size: 42, onTap: () => askLeave(context, room)),
                const Spacer(),
                ShowButton('Inviter', kind: ShowButtonKind.small, icon: Glyph.share, color: Mire.cyan, onTap: () => _share(context)),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth - HSpace.gutter * 2;
                return FillScroll(
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      _Code(s.code, width, onTap: () => _copy(context)),
                      const SizedBox(height: 18),
                      _Seats(s, room, width),
                      const Spacer(),
                      const SizedBox(height: 14),
                      _Program(s, room),
                      const SizedBox(height: 12),
                      HostTalk(hostId: s.settings.hostId, text: s.say?.text ?? '', mood: s.say?.mood ?? HostMood.moqueur, size: 98, fontSize: 16),
                      const SizedBox(height: 4),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 62,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Dots(color: context.c.soft, size: 8),
        const SizedBox(width: 14),
        Flexible(
          child: Text(text, style: HType.text(16, weight: 700, color: context.c.soft)),
        ),
      ],
    ),
  );
}

class _Code extends StatelessWidget {
  const _Code(this.code, this.width, {required this.onTap});
  final String code;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: 'Code de la partie : ${code.split('').join(' ')}. Toucher pour copier.',
    onTap: onTap,
    builder: (context, p) {
      final w = ((width - 34) / 4).clamp(40.0, 88.0);
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, l) in code.split('').indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Appear(
                delay: 250 + i * 90,
                from: const Offset(0, -40),
                child: Block(
                  color: [Mire.yellow, Mire.cyan, Mire.green, Mire.pink][i],
                  pressed: p,
                  padding: EdgeInsets.zero,
                  child: SizedBox(
                    width: w,
                    height: w * 1.06,
                    child: Center(
                      child: Text(
                        l,
                        textScaler: TextScaler.noScaling,
                        style: HType.show(w * 0.62, color: Mire.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Seats extends StatelessWidget {
  const _Seats(this.s, this.room, this.width);
  final Snapshot s;
  final RoomClient room;
  final double width;

  void _tap(BuildContext context, Player p) {
    if (p.id == s.me) {
      editProfile(context, onSaved: room.updateProfile);
    } else if (s.isCreator) {
      confirm(context, title: 'Exclure ${p.name} ?', body: 'Cette personne ne pourra plus revenir dans ce salon.', yes: 'Exclure', no: 'Laisser jouer').then((yes) {
        if (yes) room.kick(p.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cell = ((width - 31) / 4).clamp(56.0, 116.0);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 12,
      children: [for (var i = 0; i < s.maxPlayers; i++) SizedBox(width: cell, child: i < s.players.length ? _seat(context, s.players[i], cell) : _Empty(cell))],
    );
  }

  Widget _seat(BuildContext context, Player p, double cell) => Appear(
    key: ValueKey(p.id),
    sound: Sfx.pop,
    scale: 0.3,
    from: Offset.zero,
    child: Pressable(
      label: '${p.name}${p.id == s.creatorId ? ', crée la partie' : ''}${p.id == s.me ? ', c’est toi. Modifier' : ''}',
      sound: p.id == s.me || s.isCreator ? Sfx.tap : null,
      onTap: p.id == s.me || s.isCreator ? () => _tap(context, p) : null,
      builder: (context, pressed) => Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Transform.scale(
                scale: 1 - pressed * 0.06,
                child: PlayerAvatar(p.avatar, size: cell * 0.86, mood: p.connected ? AvatarMood.idle : AvatarMood.asleep),
              ),
              if (p.id == s.creatorId)
                Positioned(
                  right: -4,
                  top: -2,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(9)),
                    child: const Center(child: GlyphIcon(Glyph.crown, size: 15, color: Mire.yellow)),
                  ),
                ),
              if (p.id == s.me)
                Positioned(
                  right: -4,
                  bottom: 0,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: context.c.card, borderRadius: BorderRadius.circular(9)),
                    child: const Center(child: GlyphIcon(Glyph.edit, size: 14)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HType.text(14, weight: 750, color: context.c.text),
          ),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.cell);
  final double cell;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      children: [
        SizedBox.square(
          dimension: cell * 0.86,
          child: Center(
            child: Container(
              width: cell * 0.66,
              height: cell * 0.66,
              decoration: BoxDecoration(color: context.c.dark ? context.c.card.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.55), shape: BoxShape.circle),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text('', style: HType.text(14)),
      ],
    ),
  );
}

/// Le programme de la soirée : pack, animateur, durée.
class _Program extends StatelessWidget {
  const _Program(this.s, this.room);
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) {
    final pack = packOf(s.settings.packId), host = hostOf(s.settings.hostId);
    final on = Mire.on(pack.color);
    return TapBlock(
      label: 'Programme : ${pack.name}, animé par ${host.name}${s.isCreator ? '. Modifier' : ''}',
      onTap: s.isCreator ? () => _edit(context) : null,
      color: pack.color,
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      child: Row(
        children: [
          Art.pack(pack.icon, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitText(
                  pack.name,
                  align: Alignment.centerLeft,
                  style: HType.show(17, color: on),
                ),
                Text(
                  '${host.name}, ${s.settings.short ? '10 min' : '15 à 20 min'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HType.text(14.5, weight: 650, color: on),
                ),
                if (!s.aiLive) Text('IA débranchée : répliques de secours', style: HType.text(13, weight: 750, color: on)),
              ],
            ),
          ),
          if (s.isCreator) GlyphIcon(Glyph.settings, size: 22, color: on),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    var draft = s.settings;
    final session = context.readSession;
    await showSheet<void>(
      context,
      (sheet) => StatefulBuilder(
        builder: (context, set) {
          final locked = !session.owns(pack: draft.packId)
              ? packOf(draft.packId).id
              : !session.owns(host: draft.hostId)
              ? hostOf(draft.hostId).productId
              : null;
          return Transform.translate(
            offset: const Offset(0, -10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsPicker(settings: draft, shrink: true, onChanged: (v) => set(() => draft = v)),
                ShowButton(
                  locked == null ? 'Valider' : 'Débloquer',
                  icon: locked == null ? null : Glyph.lock,
                  color: locked == null ? Mire.red : Mire.yellow,
                  onTap: () async {
                    if (locked != null) {
                      await showProduct(context, locked);
                      if (context.mounted) set(() {});
                      return;
                    }
                    room.updateSettings(draft);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
