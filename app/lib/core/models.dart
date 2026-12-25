import '../design/avatar.dart';
import '../design/host_figure.dart';

typedef Json = Map<String, dynamic>;

/// Typographie française : la ponctuation double ne passe jamais seule à la ligne.
String typo(String s) => s.replaceAllMapped(RegExp(' ([?!:;»%€])'), (m) => '\u00a0${m[1]}').replaceAll('« ', '«\u00a0');

enum Mode { quiz, punchline, who, draw, debate, bluff }

enum Phase { lobby, intro, announce, play, judging, vote, reveal, scores, finale, podium }

class Player {
  Player(Json j)
      : id = j['id'] as String,
        name = j['name'] as String,
        avatar = Avatar.fromJson(j['avatar'] as Json),
        connected = j['connected'] as bool,
        score = j['score'] as int,
        delta = j['delta'] as int,
        rank = j['rank'] as int,
        prevRank = j['prevRank'] as int,
        done = j['done'] as bool;

  final String id, name;
  final Avatar avatar;
  final bool connected, done;
  final int score, delta, rank, prevRank;
}

class Stroke {
  Stroke(this.color, this.width, [List<int>? points]) : points = points ?? [];
  Stroke.fromJson(Json j)
      : color = j['c'] as int,
        width = j['w'] as int,
        points = (j['p'] as List).cast<int>();

  final int color, width;
  final List<int> points;

  Json toJson() => {'c': color, 'w': width, 'p': points};
}

class VoteOption {
  VoteOption(Json j)
      : id = j['id'] as String,
        text = j['text'] as String,
        side = j['side'] as String?,
        mine = j['mine'] as bool;
  final String id, text;
  final String? side;
  final bool mine;
}

sealed class RevealItem {
  const RevealItem();

  factory RevealItem.fromJson(Json j) => switch (j['kind']) {
        'text' => TextReveal(j),
        'drawing' => DrawingReveal(j),
        'side' => SideReveal(j),
        'who' => WhoReveal(j),
        'bluff' => BluffReveal(j),
        _ => QuizReveal(j),
      };
}

class TextReveal extends RevealItem {
  TextReveal(Json j)
      : playerId = j['playerId'] as String,
        text = j['text'] as String,
        points = j['points'] as int,
        comment = j['comment'] as String,
        side = j['side'] as String?,
        votes = j['votes'] as int?;
  final String playerId, text, comment;
  final int points;
  final String? side;
  final int? votes;
}

class DrawingReveal extends RevealItem {
  DrawingReveal(Json j)
      : playerId = j['playerId'] as String,
        strokes = [for (final s in j['strokes'] as List) Stroke.fromJson(s as Json)],
        saw = j['saw'] as String,
        points = j['points'] as int,
        comment = j['comment'] as String;
  final String playerId, saw, comment;
  final List<Stroke> strokes;
  final int points;
}

class SideReveal extends RevealItem {
  SideReveal(Json j)
      : winner = j['winner'] as String,
        label = j['label'] as String;
  final String winner, label;
}

class WhoReveal extends RevealItem {
  WhoReveal(Json j)
      : tally = [for (final t in j['tally'] as List) (id: (t as Json)['playerId'] as String, voters: (t['voterIds'] as List).cast<String>())],
        electedIds = (j['electedIds'] as List).cast<String>(),
        comment = j['comment'] as String;
  final List<({String id, List<String> voters})> tally;
  final List<String> electedIds;
  final String comment;
}

class BluffReveal extends RevealItem {
  BluffReveal(Json j)
      : text = j['text'] as String,
        authorIds = (j['authorIds'] as List).cast<String>(),
        voterIds = (j['voterIds'] as List).cast<String>(),
        truth = j['truth'] as bool,
        explanation = j['explanation'] as String;
  final String text, explanation;
  final List<String> authorIds, voterIds;
  final bool truth;
}

class QuizReveal extends RevealItem {
  QuizReveal(Json j)
      : question = j['question'] as String,
        choices = (j['choices'] as List).cast<String>(),
        answer = j['answerIndex'] as int,
        anecdote = j['anecdote'] as String,
        index = j['index'] as int,
        picks = [for (final p in j['picks'] as List) (id: (p as Json)['playerId'] as String, choice: p['choice'] as int, points: p['points'] as int)];
  final String question, anecdote;
  final List<String> choices;
  final int answer, index;
  final List<({String id, int choice, int points})> picks;
}

class Round {
  Round(Json j)
      : index = j['index'] as int,
        total = j['total'] as int,
        mode = Mode.values.byName(j['mode'] as String),
        title = j['title'] as String,
        isFinal = j['final'] as bool,
        spectating = j['spectating'] as bool,
        participants = (j['participants'] as List).cast<String>(),
        prompt = j['prompt'] as String,
        constraint = j['constraint'] as String?,
        sideA = (j['sides'] as Json?)?['a'] as String?,
        sideB = (j['sides'] as Json?)?['b'] as String?,
        teamA = ((j['teams'] as Json?)?['a'] as List?)?.cast<String>() ?? const [],
        teamB = ((j['teams'] as Json?)?['b'] as List?)?.cast<String>() ?? const [],
        mySide = j['mySide'] as String?,
        quizIndex = (j['quiz'] as Json?)?['index'] as int? ?? 0,
        choices = ((j['quiz'] as Json?)?['choices'] as List?)?.cast<String>() ?? const [],
        submitted = j['submitted'] as bool,
        myText = j['myText'] as String?,
        myChoice = j['myChoice'] as String?,
        options = [for (final o in (j['options'] as List?) ?? const []) VoteOption(o as Json)],
        waitLines = (j['waitLines'] as List).cast<String>(),
        step = (j['reveal'] as Json?)?['step'] as int? ?? 0,
        steps = (j['reveal'] as Json?)?['steps'] as int? ?? 0,
        items = [for (final i in ((j['reveal'] as Json?)?['items'] as List?) ?? const []) RevealItem.fromJson(i as Json)];

  final int index, total, quizIndex, step, steps;
  final Mode mode;
  final String title, prompt;
  final bool isFinal, spectating, submitted;
  final String? constraint, sideA, sideB, mySide, myText, myChoice;
  final List<String> participants, teamA, teamB, choices, waitLines;
  final List<VoteOption> options;
  final List<RevealItem> items;
}

class Award {
  Award(Json j)
      : playerId = j['playerId'] as String,
        title = j['title'] as String,
        reason = j['reason'] as String;
  final String playerId, title, reason;
}

class RoomSettings {
  const RoomSettings({this.packId = 'grand_mix', this.hostId = 'victor', this.short = false});
  RoomSettings.fromJson(Json j)
      : packId = j['packId'] as String,
        hostId = j['hostId'] as String,
        short = j['length'] == 'short';
  final String packId, hostId;
  final bool short;

  RoomSettings copyWith({String? packId, String? hostId, bool? short}) =>
      RoomSettings(packId: packId ?? this.packId, hostId: hostId ?? this.hostId, short: short ?? this.short);
  Json toJson() => {'packId': packId, 'hostId': hostId, 'length': short ? 'short' : 'normal'};
}

typedef Say = ({int id, String text, HostMood mood});

/// Photo complète de la partie, vue par ce joueur. Toute l'interface en découle :
/// se reconnecter revient à recevoir la suivante.
class Snapshot {
  Snapshot(Json j)
      : now = j['now'] as int,
        code = j['code'] as String,
        phase = Phase.values.byName(j['phase'] as String),
        key = j['key'] as String,
        startedAt = j['startedAt'] as int,
        deadline = (j['deadline'] as num?)?.round(),
        pausedUntil = (j['paused'] as Json?)?['until'] as int?,
        me = j['me'] as String,
        creatorId = j['creatorId'] as String,
        settings = RoomSettings.fromJson(j['settings'] as Json),
        minPlayers = j['minPlayers'] as int,
        maxPlayers = j['maxPlayers'] as int,
        aiLive = j['aiLive'] as bool,
        players = [for (final p in j['players'] as List) Player(p as Json)],
        say = _say(j['say'] as Json?),
        showTitle = j['showTitle'] as String?,
        round = j['round'] == null ? null : Round(j['round'] as Json),
        awards = [for (final a in (j['awards'] as List?) ?? const []) Award(a as Json)];

  static Say? _say(Json? j) => j == null ? null : (id: j['id'] as int, text: j['text'] as String, mood: HostMood.values.byName(j['mood'] as String));

  final int now, startedAt, minPlayers, maxPlayers;
  final int? deadline, pausedUntil;
  final String code, key, me, creatorId;
  final Phase phase;
  final RoomSettings settings;
  final bool aiLive;
  final List<Player> players;
  final Say? say;
  final String? showTitle;
  final Round? round;
  final List<Award> awards;

  bool get isCreator => me == creatorId;
  Player? player(String id) => players.where((p) => p.id == id).firstOrNull;
  Player get self => player(me)!;
  List<Player> get ranking => [...players]..sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.name.compareTo(b.name));
}
