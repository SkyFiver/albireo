import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import 'models.dart';

// Answer matching is separate from the free-text scoring tokenizer.
// Short titles (It, A) and the languages C, C# and C++ must remain distinct.
String answerKey(String value) => value
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll('ö', 'o')
    .replaceAll('ạ', 'a')
    .replaceAll('â', 'a')
    .replaceAll(RegExp(r'[^а-яa-z0-9+#]+'), ' ')
    .trim();
String compactKey(String value) => answerKey(value).replaceAll(' ', '');

const rarityIds = [
  'cosmic_dust',
  'orbital_swarm',
  'anomaly',
  'dark_sector',
  'one_in_a_krillion',
];

// Extra spellings are only considered when the associated entry exists
// among this question's answers. The catalog is the authority for points.
const _aliases = <String, List<String>>{
  'minecraft': ['майнкрафт', 'майнкрафт джава', 'майн'],
  'gtav': [
    'гта 5',
    'gta 5',
    'grand theft auto v',
    'grand theft auto 5',
    'гта пять',
  ],
  'counterstrike': [
    'кс',
    'контр страйк',
    'контрстрайк',
    'кс го',
    'cs go',
    'cs2',
  ],
  'fortnite': ['фортнайт'],
  'roblox': ['роблокс'],
  'terraria': ['террария'],
  'skyrim': ['скайрим'],
  'valorant': ['валорант'],
  'playstation': ['плейстейшен', 'плейстейшн', 'плейстейшн сони'],
  'xbox': ['иксбокс', 'икс бокс'],
  'ps5': ['пс5', 'playstation 5'],
  'ps4': ['пс4', 'playstation 4'],
  'apple': ['эппл', 'эпл'],
  'xiaomi': ['сяоми', 'ксиаоми'],
  'samsung': ['самсунг'],
  'huawei': ['хуавей'],
  'youtube': ['ютуб', 'ютюб'],
  'instagram': ['инстаграм', 'инста'],
  'tiktok': ['тик ток'],
  'whatsapp': ['ватсап', 'вотсап'],
  'telegram': ['телеграм', 'телега', 'тг'],
  'vk': ['вконтакте', 'вк'],
  'python': ['питон', 'пайтон'],
  'javascript': ['джаваскрипт', 'js'],
  'java': ['джава'],
  'thebeatles': ['битлз', 'битлы'],
  'queen': ['куин', 'квин'],
  'linkinpark': ['линкин парк'],
  'navi': ['нави', 'натус винсере'],
  'teamspirit': ['тим спирит'],
  'dota2': ['дота 2', 'дота'],
  'leonkennedy': ['леон с кеннеди', 'leon s kennedy'],
  'гагарин': ['юрий гагарин', 'юрий алексеевич гагарин', 'yuri gagarin'],
  'сша': ['соединенные штаты америки', 'соединенные штаты', 'usa'],
  'великобритания': ['соединенное королевство', 'британия', 'uk'],
  'помидор': ['томат', 'томаты', 'помидоры'],
  'картофель': ['картошка'],
  'мобильныйтелефон': ['телефон', 'мобильник', 'сотовый'],
  'холодильник': ['холодос'],
  'микроволновка': ['свч', 'микроволновая печь'],
  'человекпаук': ['спайдермен', 'спайдер мен'],
};
const _letters = {
  'а': 'a',
  'б': 'b',
  'в': 'v',
  'г': 'g',
  'д': 'd',
  'е': 'e',
  'ж': 'zh',
  'з': 'z',
  'и': 'i',
  'й': 'y',
  'к': 'k',
  'л': 'l',
  'м': 'm',
  'н': 'n',
  'о': 'o',
  'п': 'p',
  'р': 'r',
  'с': 's',
  'т': 't',
  'у': 'u',
  'ф': 'f',
  'х': 'h',
  'ц': 'ts',
  'ч': 'ch',
  'ш': 'sh',
  'щ': 'sch',
  'ъ': '',
  'ы': 'y',
  'ь': '',
  'э': 'e',
  'ю': 'yu',
  'я': 'ya',
};
String _latin(String text) =>
    text.split('').map((ch) => _letters[ch] ?? ch).join();
String _stem(String word) {
  if (word.length < 4) return word;
  return word.replaceFirst(
    RegExp(r'(ами|ями|ого|ему|ий|ая|ые|ов|ах|ях|ам|ям|ом|[аоуеыияь])$'),
    '',
  );
}

class CatalogAnswer {
  final String ru, en;
  final Rarity rarity;
  final int points;
  late final String ruKey = answerKey(ru), enKey = answerKey(en);
  late final aliases = <String>{
    ...?_aliases[compactKey(ru)],
    if (ruKey == enKey) ...?_aliases[compactKey(en)],
  };
  CatalogAnswer.fromJson(Json a)
    : ru = a['ru'],
      en = a['en'],
      rarity = Rarity.values[rarityIds.indexOf(a['rarity'])],
      points = a['points'] {
    if (ru.isEmpty || en.isEmpty || rankIndex(points) != rarity.index)
      throw const FormatException('Некорректный вариант ответа');
  }
}

// Allow one typo or a swapped pair when suggesting, never when grading.
bool _near(String input, String target) {
  if ((input.length - target.length).abs() > 1) return false;
  int i = 0;
  while (i < input.length && i < target.length && input[i] == target[i]) {
    i++;
  }
  if (input.length != target.length) {
    final (longer, shorter) = input.length > target.length
        ? (input, target)
        : (target, input);
    return longer.substring(i + 1) == shorter.substring(i);
  }
  if (i == input.length) return true;
  if (input.substring(i + 1) == target.substring(i + 1)) return true;
  return i + 1 < input.length &&
      input[i] == target[i + 1] &&
      input[i + 1] == target[i] &&
      input.substring(i + 2) == target.substring(i + 2);
}

int _priority(String key, String query) {
  final flat = key.replaceAll(' ', '');
  if (flat.startsWith(query)) return 0;
  final parts = key.split(' ');
  if (parts.any((p) => p.startsWith(query))) return 1;
  if (query.length >= 3) {
    final translit = _latin(query);
    for (final p in [flat, ...parts]) {
      if (translit.length >= 3 && _latin(p).startsWith(translit)) return 2;
      if (_stem(query).length >= 3 && _stem(query) == _stem(p)) return 2;
    }
  }
  if (query.length < 4) return 9;
  for (final part in [flat, ...parts]) {
    if (part.length < 4) continue;
    if (_near(query, part)) return 2;
    if (part.length > query.length &&
        _near(query, part.substring(0, query.length)))
      return 3;
  }
  return 9;
}

class Prompt {
  final String id, category, textRu, textEn;
  final List<CatalogAnswer> answers;
  final _index = <String, CatalogAnswer>{};
  Prompt.fromJson(Json j, this.category)
    : id = j['id'],
      textRu = j['text']['ru'],
      textEn = j['text']['en'],
      answers = List.unmodifiable(
        (j['answers'] as List).map((a) => CatalogAnswer.fromJson(a)),
      ) {
    for (final answer in answers) {
      for (final key in [answer.ruKey, answer.enKey]) {
        final k = key.replaceAll(' ', '');
        if (k.isEmpty || (_index[k] != null && _index[k] != answer))
          throw FormatException('Неоднозначный ответ: $id / $key');
        _index[k] = answer;
      }
    }
  }
  String display(bool english) => english ? textEn : textRu;
  CatalogAnswer? exact(String input) {
    final k = compactKey(input);
    if (_index[k] != null) return _index[k];
    for (final a in answers) {
      if (a.aliases.any((alias) => compactKey(alias) == k)) return a;
    }
    return null;
  }

  List<String> suggest(String input, {bool english = false}) {
    final query = compactKey(input);
    if (query.length < 2 || _index.containsKey(query)) return const [];
    final tokens = answerKey(input)
        .split(' ')
        .where((w) => w.length >= 4 && !ignored.contains(w))
        .toSet();
    final hits = <({int priority, String label})>[];
    for (final a in answers) {
      final ru = _priority(a.ruKey, query), en = _priority(a.enKey, query);
      var best = min(ru, en);
      for (final alias in a.aliases) {
        if (compactKey(alias).startsWith(query)) best = 0;
      }
      if (best == 9 && tokens.isNotEmpty) {
        final matches = [a.ruKey, a.enKey].any(
          (form) =>
              form.split(' ').where((w) => w.length >= 4).any(tokens.contains),
        );
        if (matches) best = 4;
      }
      if (best == 9) continue;
      final label = en < ru || en == ru && english ? a.en : a.ru;
      hits.add((label: label, priority: best));
    }
    hits.sort((a, b) {
      final cmp = a.priority.compareTo(b.priority);
      if (cmp != 0) return cmp;
      final len = a.label.length.compareTo(b.label.length);
      return len != 0 ? len : a.label.compareTo(b.label);
    });
    // Do not mix weak spelling matches with real prefix matches.
    return hits
        .where((v) => v.priority < 2 || hits.first.priority >= 2)
        .take(3)
        .map((v) => v.label)
        .toList();
  }
}

class PromptRepository {
  final List<Prompt> all;
  factory PromptRepository.parse(String data) {
    final root = jsonDecode(data) as Json;
    final rarities = {for (final r in root['rarities']) r['id']: r['points']};
    final items = <Prompt>[];
    for (final category in root['categories']) {
      for (final q in category['questions']) {
        final prompt = Prompt.fromJson(q, category['id']);
        if (!categories.contains(prompt.category) ||
            prompt.answers.isEmpty ||
            prompt.answers.any(
              (a) => rarities[rarityIds[a.rarity.index]] != a.points,
            ))
          throw FormatException('Ошибка каталога: ${prompt.id}');
        items.add(prompt);
      }
    }
    return PromptRepository._(List.unmodifiable(items));
  }
  PromptRepository._(this.all) {
    if (all.map((q) => q.id).toSet().length != all.length ||
        categories.any((id) => byCategory(id).length < 7))
      throw const FormatException('Неполный каталог');
  }
  static Future<PromptRepository> load() async => PromptRepository.parse(
    await rootBundle.loadString('assets/data/prompts_catalog.json'),
  );
  List<Prompt> byCategory(String id) =>
      all.where((p) => p.category == id).toList();
  List<Prompt> select(DiveLaunchConfig cfg) {
    final rng = Random(stableSeed(cfg.seedOrDate));
    if (cfg.mode == Mode.themed) {
      final pool = byCategory(categories[cfg.packId!])..shuffle(rng);
      return pool.take(cfg.promptCount).toList();
    }
    final ids = [...categories]..shuffle(rng);
    return [
      for (final id in ids.take(cfg.promptCount))
        (byCategory(id)..shuffle(rng)).first,
    ];
  }
}

abstract interface class AnswerEvaluator {
  PullEvaluationResult evaluate(
    DiveSessionState state,
    Prompt question,
    String input, {
    Iterable<DiveSummaryArgs> history = const [],
  });
}

const ignored = {
  'а',
  'это',
  'как',
  'что',
  'я',
  'у',
  'с',
  'на',
  'и',
  'из',
  'в',
  'для',
  'бы',
  'по',
  'он',
  'или',
  'мой',
  'вот',
  'ну',
  'же',
  'мне',
  'the',
  'a',
  'an',
  'and',
  'to',
  'it',
  'of',
  'in',
  'with',
  'is',
  'my',
  'for',
  'on',
  'i',
  'or',
};
String normalize(String input) => input
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[^a-zа-я0-9]+'), ' ')
    .split(' ')
    .where((w) => w.isNotEmpty && !ignored.contains(w))
    .join(' ');

int deltaMeters(int points, int streak) {
  if (points <= 0) return 0;
  final base = [15, 45, 120, 260, 450][rankIndex(points)];
  return base +
      max<int>(0, points - 450) +
      (points >= 351 ? max<int>(0, streak - 1) * 500 : 0);
}

class LocalEvaluator implements AnswerEvaluator {
  const LocalEvaluator();
  @override
  PullEvaluationResult evaluate(
    DiveSessionState state,
    Prompt question,
    String input, {
    Iterable<DiveSummaryArgs> history = const [],
  }) {
    final clean = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    final a = normalize(clean);
    final previous = state.answers.map((e) => normalize(e.answerText)).toList();
    final words = a.split(' ').toSet();
    final known = question.exact(clean);
    final same = state.answers.any(
      (e) =>
          e.answerText.isNotEmpty &&
          (known != null
              ? question.exact(e.answerText) == known
              : (a.isNotEmpty && normalize(e.answerText) == a)),
    );
    int points = 0;
    String? reason;
    if (same) {
      reason = 'Такой ответ уже был в этом полёте. Попробуй другую идею.';
    } else if (known != null) {
      points = known.points;
    } else if (a.isEmpty || RegExp(r'^(.)\1+$').hasMatch(a)) {
      reason = 'Нет сигнала. Ракета остаётся на той же высоте.';
    } else {
      // Retain local free-text scoring when a player deliberately skips the hint.
      final nearCommon = question.answers
          .where((e) => e.rarity.index <= 1)
          .expand((e) => [e.ru, e.en])
          .map(normalize)
          .any((s) => s.isNotEmpty && s.split(' ').every(words.contains));
      final letters = a.replaceAll(' ', '').split('').toSet().length;
      final specific = RegExp(r'\d').hasMatch(a);
      final title =
          RegExp(r'[:«»“”]|\s[-—]\s').hasMatch(clean) && words.length >= 3;
      final unusual = words.length == 1 && letters >= 6;
      int repeat = 0;
      for (final report in history.take(80)) {
        for (final e in report.entries) {
          if (normalize(e.answerText) == a)
            repeat += e.promptId == question.id ? 2 : 1;
        }
      }
      final nearRepeat = previous.where((v) => v.isNotEmpty).any((v) {
        final set = v.split(' ').toSet();
        return set.intersection(words).length / max(set.length, words.length) >=
            .66;
      });
      final detail = min(4, words.length - 1) * 44 + min(15, letters) * 9;
      final raw =
          109 +
          detail +
          (specific ? 49 : 0) +
          (title ? 73 : 0) +
          (unusual ? 52 : 0);
      points =
          (raw.clamp(0, 520).toInt() -
                  min(repeat * 39, 196) -
                  (nearRepeat ? 120 : 0) -
                  (nearCommon ? 95 : 0))
              .clamp(35, 520)
              .toInt();
      if (words.length == 1 && letters <= 3 || RegExp(r'^\d+$').hasMatch(a))
        points = min(110, points);
      if (a.split(' ').length > words.length * 2) points = min(140, points);
    }
    final tier = known != null && points > 0
        ? known.rarity.index
        : rankIndex(points);
    final streak = points >= 351
        ? (state.answers.lastOrNull?.streak ?? 0) + 1
        : 0;
    final delta = deltaMeters(points, streak);
    final player = state.config.players.isEmpty
        ? ''
        : state.config.players[state.currentIndex %
              state.config.players.length];
    return PullEvaluationResult(
      state.currentIndex,
      question.display(state.config.english),
      clean,
      Rarity.values[tier],
      points,
      delta,
      reason ?? comments[tier],
      player,
      promptId: question.id,
      streak: streak,
      telemetry: FlightTelemetry(state.depthMeters, state.depthMeters + delta),
    );
  }
}
