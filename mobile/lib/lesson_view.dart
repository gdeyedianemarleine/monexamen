/// Mise en page des cours : en-tête, blocs, activités, sommaire et bilan.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'answers.dart';
import 'design.dart';
import 'lab.dart' show ScienceLab;

typedef LessonDoc = Map<String, dynamic>;

/// Illustration facultative, affichée après le premier bloc d’explication.
Widget? Function(Map<String, dynamic> doc)? lessonIllustration;

/// Dernier mode de lecture choisi pendant cette session.
bool lessonFullPage = false;

// ---------------------------------------------------------------- Textes

const _abbreviations = {
  'p', 'pp', 'ex', 'cf', 'fig', 'art', 'chap', 'éd', 'vol', 'n', 'no', //
  'av', 'apr', 'env', 'etc', 'mm', 'mme', 'mlle', 'dr', 'pr', 'st', 'ste',
  'mr', 'mrs', 'ms', 'vs', 'z', 'bzw', 'usw', 'ca', 'nr', 'evtl', 'ej',
  'sr', 'sra', 'ud', 'uds', 'approx', 'tél', 'réf',
};

bool _upper(String c) => c.toLowerCase() != c;

bool _endsSentence(String segment, String? subject) {
  final before = segment.substring(0, segment.length - 1);
  final words = before.trim().split(RegExp(r'\s+'));
  final word = words.last.replaceAll(RegExp(r'^[«“"(\[]+'), '');
  if (word.isEmpty) return true;
  final numeric = RegExp(r'^\d+$').hasMatch(word);
  // « 1. Mesurer » reste entier, comme « am 3. Oktober ».
  if (numeric && (words.length == 1 || subject == 'Allemand')) return false;
  // « Mme » s’abrège, mais « 12 mm. » termine bien une phrase.
  final measured =
      words.length > 1 && RegExp(r'\d$').hasMatch(words[words.length - 2]);
  if (word == 'M') return false;
  if (!measured && _abbreviations.contains(word.toLowerCase())) return false;
  if (RegExp(r'^[^\d\s]+\.').hasMatch(word)) return false; // J.-C., a.m.
  if (word.length == 1 && _upper(word)) return measured; // J. Dupont
  return true;
}

/// Découpe un texte en phrases. Les morceaux mis bout à bout redonnent
/// exactement le texte. En cas de doute, la phrase n’est pas coupée.
List<String> splitSentences(String text, {String? subject}) {
  final parts = <String>[];
  int start = 0, depth = 0;
  bool straight = false;
  for (int i = 0; i < text.length; i++) {
    final c = text[i];
    if ('«“('.contains(c)) depth++;
    if ('»”)'.contains(c) && depth > 0) depth--;
    if (c == '"') straight = !straight;
    if (depth > 0 || straight || i < start) continue;
    if (c == '\n') {
      if (text.substring(start, i).trim().isNotEmpty) {
        parts.add(text.substring(start, i + 1));
        start = i + 1;
      }
      continue;
    }
    final inside = text.substring(start, i).trimRight();
    if (inside.isEmpty) continue;
    final closing = '»”"'.contains(c) && RegExp(r'[.!?…]$').hasMatch(inside);
    if (!closing && !'.!?…'.contains(c)) continue;
    // « danke ich … Lehrer » : ces points de suspension marquent un blanc.
    if (c == '…' && ' \u00a0\u202f'.contains(text[i - 1])) continue;
    if (i + 2 >= text.length || text[i + 1] != ' ') continue;
    final next = text[i + 2];
    if (!_upper(next) && !'«“'.contains(next)) continue;
    if (c == '.' &&
        !inside.endsWith('.') &&
        !_endsSentence(text.substring(start, i + 1), subject)) {
      continue;
    }
    parts.add(text.substring(start, i + 2));
    start = i + 2;
  }
  if (start < text.length) parts.add(text.substring(start));
  return parts.isEmpty ? [text] : parts;
}

/// Morceaux affichés pour un bloc, dans l’ordre et sans rien changer au texte.
List<String> blockPieces(LessonDoc block, {String? subject}) {
  final text = block['data']['text'] as String;
  final parts = splitSentences(text, subject: subject);
  switch (block['type']) {
    case 'situation':
    case 'example':
      return parts;
    case 'text':
      final grouped = <String>[];
      for (final part in parts) {
        if (grouped.isNotEmpty &&
            !grouped.last.endsWith('\n') &&
            grouped.last.length + part.length <= 150) {
          grouped.last += part;
        } else {
          grouped.add(part);
        }
      }
      return grouped;
    default:
      return [text];
  }
}

int countWords(String text) => text
    .split(RegExp(r'\s+'))
    .where((w) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(w))
    .length;

/// Mots que l’élève lit, corrections non comprises.
int lessonWords(LessonDoc doc) {
  int words = 0;
  for (final b in (doc['blocks'] as List)) {
    final d = b['data'];
    words += countWords('${d['text']}');
    if (d['options'] case final List options) {
      words += countWords(options.join(' '));
    }
    if (b['type'] == 'card') words += countWords('${d['answer']}');
  }
  return words;
}

/// 130 mots par minute : une lecture attentive, plus lente qu’un récit.
int readingMinutes(LessonDoc doc) =>
    math.max(1, (lessonWords(doc) / 130).ceil());

String levelLabel(String level) => switch (level) {
      'BEPC' => 'BEPC · 3e',
      'BAC' => 'BAC · Terminale',
      _ => level,
    };

// ---------------------------------------------------------------- Styles

class SubjectStyle {
  const SubjectStyle(this.icon, this.color, {this.steps = false});
  final IconData icon;
  final Color color;

  /// Vrai quand un exemple se lit comme un calcul numéroté.
  final bool steps;
}

SubjectStyle subjectStyle(String? subject) => switch (subject) {
      'Mathématiques' => const SubjectStyle(
          Icons.functions_rounded, Color(0xff4a35c4),
          steps: true),
      'Physique-Chimie' => const SubjectStyle(
          Icons.science_outlined, Color(0xff1559b0),
          steps: true),
      'Physique appliquée' =>
        const SubjectStyle(Icons.bolt_outlined, Color(0xff1559b0), steps: true),
      'Sciences de la Vie et de la Terre' =>
        const SubjectStyle(Icons.eco_outlined, Color(0xff1c6b3a)),
      'Français' =>
        const SubjectStyle(Icons.menu_book_outlined, Color(0xffa3264f)),
      'Anglais' ||
      'Espagnol' ||
      'Allemand' =>
        const SubjectStyle(Icons.translate_rounded, Color(0xff8a3b8f)),
      'Histoire-Géographie' =>
        const SubjectStyle(Icons.public_rounded, Color(0xff8a4710)),
      'EDHC' => const SubjectStyle(Icons.groups_outlined, Color(0xff0b6b73)),
      'Philosophie' =>
        const SubjectStyle(Icons.psychology_outlined, Color(0xff4b4a68)),
      'Arts plastiques' =>
        const SubjectStyle(Icons.palette_outlined, Color(0xffa33a1c)),
      'Éducation musicale' =>
        const SubjectStyle(Icons.music_note_outlined, Color(0xff7a3aa8)),
      'EPS' =>
        const SubjectStyle(Icons.directions_run_rounded, Color(0xffa83222)),
      'Informatique' || 'Technologie' => const SubjectStyle(
          Icons.computer_outlined, Color(0xff26588c),
          steps: true),
      'Électronique' || 'Électrotechnique' => const SubjectStyle(
          Icons.memory_rounded, Color(0xff0f5f86),
          steps: true),
      'Mécanique' || 'Génie civil' => const SubjectStyle(
          Icons.architecture_rounded, Color(0xff5b4a3a),
          steps: true),
      'Comptabilité' ||
      'Gestion' ||
      'Économie' ||
      'Sciences économiques et sociales' =>
        const SubjectStyle(Icons.query_stats_rounded, jade, steps: true),
      _ => const SubjectStyle(Icons.auto_stories_outlined, Color(0xff4a35c4)),
    };

class BlockStyle {
  const BlockStyle(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

const _blue = Color(0xff1559b0);
const _amber = Color(0xff875000);
const _brick = Color(0xffa33a1c);
const _violet = Color(0xff5535d8);

const blockStyles = <String, BlockStyle>{
  'situation':
      BlockStyle('Situation d’apprentissage', Icons.place_outlined, _amber),
  'objective': BlockStyle('Objectif', Icons.flag_outlined, _violet),
  'prior': BlockStyle('Prérequis', Icons.checklist_rounded, Color(0xff4b4a68)),
  'discovery': BlockStyle('Découverte', Icons.explore_outlined, jade),
  'text': BlockStyle('Explication', Icons.menu_book_outlined, _violet),
  'definition':
      BlockStyle('Définition', Icons.bookmark_border_rounded, _violet),
  'example': BlockStyle('Exemple résolu', Icons.fact_check_outlined, jade),
  'guided': BlockStyle('Exercice guidé', Icons.signpost_outlined, _blue),
  'card': BlockStyle('Carte mémoire', Icons.style_outlined, _violet),
  'scale': BlockStyle('Proportionnalité', Icons.linear_scale_rounded, _blue),
  'practice': BlockStyle('Application', Icons.edit_outlined, _blue),
  'summary': BlockStyle('À retenir', Icons.push_pin_outlined, _amber),
  'choice': BlockStyle('QCM', Icons.quiz_outlined, _violet),
  'boolean': BlockStyle('Vrai ou faux', Icons.rule_rounded, _violet),
  'gap': BlockStyle('Texte à trous', Icons.short_text_rounded, _violet),
  'remedy': BlockStyle('Remédiation', Icons.healing_outlined, _brick),
  'lab': BlockStyle('Laboratoire interactif', Icons.science_outlined, _blue),
  'next': BlockStyle('Pour aller plus loin', Icons.trending_up_rounded, jade),
};

BlockStyle blockStyle(String? type) =>
    blockStyles[type] ??
    const BlockStyle('Activité', Icons.auto_stories_outlined, _violet);

/// Teinte lisible sur le fond courant, y compris en thème sombre.
Color _tone(BuildContext context, Color color) =>
    Theme.of(context).brightness == Brightness.dark
        ? Color.lerp(color, Colors.white, .66)!
        : color;

Color _tint(BuildContext context, Color color, [double alpha = .08]) =>
    Color.alphaBlend(_tone(context, color).withValues(alpha: alpha),
        Theme.of(context).colorScheme.surface);

Duration _motion(BuildContext context, int millis) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: millis);

const _reading = TextStyle(fontSize: 16, height: 1.55);

// ---------------------------------------------------------------- En-tête

class LessonHeader extends StatelessWidget {
  const LessonHeader(this.doc, {super.key});
  final LessonDoc doc;
  @override
  Widget build(BuildContext context) {
    final style = subjectStyle(doc['subject']);
    final minutes = readingMinutes(doc);
    Widget fact(IconData icon, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 6),
          Flexible(
              child: Text(text,
                  style: const TextStyle(color: Colors.white, fontSize: 13)))
        ]);
    return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: style.color, borderRadius: BorderRadius.circular(24)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(style.icon, color: Colors.white, size: 26),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${doc['subject']}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 14),
          Semantics(
              header: true,
              child: Text('${doc['title']}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.2,
                      letterSpacing: -.5,
                      fontWeight: FontWeight.w800))),
          if ('${doc['skill'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${doc['skill']}',
                style: const TextStyle(
                    color: Colors.white, fontSize: 15, height: 1.4)),
          ],
          const SizedBox(height: 16),
          Wrap(spacing: 18, runSpacing: 8, children: [
            fact(Icons.school_outlined, levelLabel('${doc['level']}')),
            fact(Icons.schedule_rounded,
                'Environ $minutes min de lecture, sans les exercices'),
          ]),
        ]));
  }
}

class LessonModePicker extends StatelessWidget {
  const LessonModePicker(this.full, this.onChanged, {super.key});
  final bool full;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Mode de lecture',
      container: true,
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (value, label) in const [
          (false, 'Étape par étape'),
          (true, 'Page complète')
        ])
          ChoiceChip(
              label: Text(label),
              selected: full == value,
              onSelected: (_) {
                if (full != value) onChanged(value);
              })
      ]));
}

// ---------------------------------------------------------------- Blocs

class LessonBlockCard extends StatelessWidget {
  const LessonBlockCard(
      {super.key, required this.block, required this.doc, this.activity});
  final LessonDoc block, doc;
  final Widget? activity;

  bool get _illustrated {
    bool explains(dynamic b) => ['text', 'definition'].contains(b['type']);
    if (!explains(block)) return false;
    final first = (doc['blocks'] as List).firstWhere(explains);
    return first['id'] == block['id'];
  }

  @override
  Widget build(BuildContext context) {
    final style = blockStyle(block['type']);
    final tone = _tone(context, style.color);
    final scheme = Theme.of(context).colorScheme;
    final type = block['type'];
    final tinted =
        const {'situation', 'summary', 'remedy', 'next'}.contains(type);
    final framed = type == 'definition' || type == 'summary';
    final alt = '${block['alt'] ?? ''}';
    final illustration = _illustrated ? lessonIllustration?.call(doc) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: tinted ? _tint(context, style.color) : scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  width: framed ? 2 : 1,
                  color: framed ? tone : scheme.outlineVariant)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: _tint(context, style.color, .1),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(style.icon, color: tone, size: 22)),
              const SizedBox(width: 12),
              Expanded(
                  child: Semantics(
                      header: true,
                      child: Text(style.label,
                          style: TextStyle(
                              color: tone,
                              fontSize: 17,
                              fontWeight: FontWeight.w800)))),
            ]),
            if (type != 'card') ...[
              const SizedBox(height: 14),
              _BlockText(block, doc['subject']),
            ],
            if (alt.isNotEmpty)
              ExpansionTile(
                  title: const Text('Description du visuel'),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [Text(alt, style: _reading)]),
            if (activity != null) ...[
              const SizedBox(height: 16),
              activity!,
            ],
          ])),
      if (illustration != null) ...[
        const SizedBox(height: 14),
        illustration,
      ],
    ]);
  }
}

class _BlockText extends StatelessWidget {
  const _BlockText(this.block, this.subject);
  final LessonDoc block;
  final String? subject;

  @override
  Widget build(BuildContext context) {
    final type = block['type'];
    final style = blockStyle(type);
    final tone = _tone(context, style.color);
    final pieces = blockPieces(block, subject: subject);
    if (type == 'example' && pieces.length > 1) {
      final numbered = subjectStyle(subject).steps;
      return Column(children: [
        for (final (i, piece) in pieces.indexed)
          IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                ExcludeSemantics(
                    child: SizedBox(
                        width: 28,
                        child: Column(children: [
                          Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  color: _tint(context, style.color, .1),
                                  shape: BoxShape.circle),
                              child: _checks(piece)
                                  ? Icon(Icons.check_rounded,
                                      size: 17, color: tone)
                                  : numbered
                                      ? Text('${i + 1}',
                                          textScaler: TextScaler.noScaling,
                                          style: TextStyle(
                                              color: tone,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800))
                                      : Icon(Icons.circle,
                                          size: 8, color: tone)),
                          if (i + 1 < pieces.length)
                            Expanded(
                                child: Container(
                                    width: 2,
                                    color: _tint(context, style.color, .22))),
                        ]))),
                const SizedBox(width: 12),
                Expanded(
                    child: Padding(
                        padding: EdgeInsets.only(
                            top: 2, bottom: i + 1 < pieces.length ? 16 : 0),
                        child: Text(piece.trimRight(), style: _reading))),
              ])),
      ]);
    }
    final question = type == 'situation' &&
        pieces.length > 1 &&
        pieces.last.trimRight().endsWith('?');
    final base = switch (type) {
      'situation' ||
      'definition' ||
      'summary' =>
        _reading.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
      'choice' ||
      'boolean' ||
      'gap' =>
        _reading.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      _ => _reading,
    };
    // Une situation reste un récit : seule sa question finale est détachée.
    final shown = type == 'situation'
        ? question
            ? [pieces.take(pieces.length - 1).join(), pieces.last]
            : [pieces.join()]
        : pieces;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, piece) in shown.indexed)
        Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: Text(piece.trimRight(),
                style: question && i == 1
                    ? base.copyWith(fontWeight: FontWeight.w800)
                    : base)),
    ]);
  }

  static bool _checks(String piece) =>
      RegExp(r'^(Vérif|Contrôl)').hasMatch(piece);
}

// ---------------------------------------------------------------- Activités

/// Activité d’un bloc. [given] vaut l’indice choisi ou le texte saisi.
class LessonActivity extends StatelessWidget {
  const LessonActivity(
      {super.key,
      required this.block,
      required this.subject,
      this.correct,
      this.given,
      this.onAnswer});
  final LessonDoc block;
  final String? subject;
  final bool? correct;
  final Object? given;
  final void Function(bool correct, Object given)? onAnswer;

  static const types = {'lab', 'card', 'scale', 'gap', 'choice', 'boolean'};

  @override
  Widget build(BuildContext context) {
    final d = block['data'];
    switch (block['type']) {
      case 'lab':
        return ScienceLab(
            key: ValueKey(block['id']), model: block['settings']['model']);
      case 'card':
        return FlipCard(question: d['text'], answer: d['answer']);
      case 'scale':
        return _Scale(block['settings']['factor']);
      case 'gap':
        if (correct == null) {
          return AnswerField(
              onSubmit: (text) => onAnswer?.call(
                  acceptsAnswer(text, d['answer'],
                      subject: subject, question: d['text'] ?? ''),
                  text));
        }
      case 'choice':
      case 'boolean':
        if (correct == null) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in (d['options'] as List).asMap().entries)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12)),
                          onPressed: () => onAnswer?.call(
                              entry.key == d['answer'], entry.key),
                          child: Row(children: [
                            _Letter(entry.key),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text('${entry.value}',
                                    style: TextStyle(
                                        fontSize: 16,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface)))
                          ]))),
              ]);
        }
      default:
        return const SizedBox.shrink();
    }
    return AnswerReview(
        data: d, subject: subject, correct: correct!, given: given);
  }
}

class _Letter extends StatelessWidget {
  const _Letter(this.index);
  final int index;
  @override
  Widget build(BuildContext context) => Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          shape: BoxShape.circle),
      child: Text(String.fromCharCode(65 + index),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w800)));
}

/// Saisie courte. Une réponse vide n’est jamais corrigée.
class AnswerField extends StatefulWidget {
  const AnswerField(
      {super.key, required this.onSubmit, this.label = 'Vérifier'});
  final ValueChanged<String> onSubmit;
  final String label;
  @override
  State<AnswerField> createState() => _AnswerFieldState();
}

class _AnswerFieldState extends State<AnswerField> {
  final text = TextEditingController();
  final focus = FocusNode();
  String? error;

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  void submit() {
    if (text.text.trim().isEmpty) {
      setState(() => error = 'Écris ta réponse avant de vérifier.');
      focus.requestFocus();
      return;
    }
    widget.onSubmit(text.text.trim());
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
            controller: text,
            focusNode: focus,
            maxLength: 100,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            onFieldSubmitted: (_) => submit(),
            decoration: InputDecoration(
                labelText: 'Ta réponse',
                counterText: '',
                errorText: error,
                errorMaxLines: 3)),
        const SizedBox(height: 12),
        FilledButton(onPressed: submit, child: Text(widget.label)),
      ]);
}

/// Correction d’une question, avec le choix de l’élève et la bonne réponse.
class AnswerReview extends StatelessWidget {
  const AnswerReview(
      {super.key,
      required this.data,
      required this.subject,
      required this.correct,
      this.given});
  final LessonDoc data;
  final String? subject;
  final bool correct;
  final Object? given;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(context, correct ? jade : _brick);
    final options = data['options'] as List?;
    final own = given is String ? given as String : null;
    final accent = options == null &&
        own != null &&
        checkAnswer(own, '${data['answer']}') == AnswerCheck.accent;
    Widget line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(TextSpan(style: _reading, children: [
          TextSpan(
              text: '$label : ',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: value),
        ])));
    return Semantics(
        liveRegion: true,
        container: true,
        child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: _tint(context, correct ? jade : _brick, .1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: tone)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    _Mark(correct, tone),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(correct ? 'Bravo !' : 'À revoir',
                            style: TextStyle(
                                color: tone,
                                fontSize: 18,
                                fontWeight: FontWeight.w800))),
                  ]),
                  const SizedBox(height: 12),
                  if (options != null)
                    for (final (i, option) in options.indexed)
                      _Option('$option',
                          own: given == i, right: i == data['answer'])
                  else ...[
                    if (own != null) line('Ta réponse', own),
                    if (!correct || own == null || accent)
                      line('Réponse attendue', '${data['answer']}'),
                    if (accent)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                              correct
                                  ? 'Ta réponse est acceptée. Pense aux accents quand tu l’écris.'
                                  : 'Seuls les accents diffèrent. Dans cette matière, ils comptent.',
                              style: _reading)),
                  ],
                  Text('${data['feedback'] ?? ''}', style: _reading),
                ])));
  }
}

class _Option extends StatelessWidget {
  const _Option(this.text, {required this.own, required this.right});
  final String text;
  final bool own, right;
  @override
  Widget build(BuildContext context) {
    final shown = own || right;
    final tone = right
        ? _tone(context, jade)
        : own
            ? _tone(context, _brick)
            : Theme.of(context).colorScheme.onSurface;
    return MergeSemantics(
        child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                  right
                      ? Icons.check_circle_outline_rounded
                      : own
                          ? Icons.cancel_outlined
                          : Icons.circle_outlined,
                  size: 22,
                  color: tone),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(text,
                        style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight:
                                shown ? FontWeight.w700 : FontWeight.w400)),
                    if (shown)
                      Text(
                          own && right
                              ? 'Ton choix · Bonne réponse'
                              : own
                                  ? 'Ton choix'
                                  : 'Bonne réponse',
                          style: TextStyle(color: tone, fontSize: 13)),
                  ])),
            ])));
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.correct, this.color);
  final bool correct;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: _motion(context, correct ? 420 : 200),
          builder: (_, t, child) => CustomPaint(
              painter: correct ? _Ripple(t, color) : null,
              child: Transform.scale(
                  scale: correct ? Curves.easeOutBack.transform(t) : 1,
                  child: child)),
          child: Icon(
              correct ? Icons.check_circle_rounded : Icons.lightbulb_outline,
              color: color,
              size: 30)));
}

class _Ripple extends CustomPainter {
  _Ripple(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    canvas.drawCircle(
        size.center(Offset.zero),
        12 + 14 * t,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color.withValues(alpha: .6 * (1 - t)));
  }

  @override
  bool shouldRepaint(_Ripple old) => old.t != t || old.color != color;
}

class _Scale extends StatefulWidget {
  const _Scale(this.factor);
  final int factor;
  @override
  State<_Scale> createState() => _ScaleState();
}

class _ScaleState extends State<_Scale> {
  int value = 3;
  @override
  Widget build(BuildContext context) => Column(children: [
        Slider(
            min: 1,
            max: 10,
            divisions: 9,
            label: '$value',
            semanticFormatterCallback: (v) =>
                '${v.round()} × ${widget.factor} = ${v.round() * widget.factor}',
            value: value.toDouble(),
            onChanged: (v) => setState(() => value = v.round())),
        Text('$value × ${widget.factor} = ${value * widget.factor}',
            style: _reading.copyWith(fontWeight: FontWeight.w700)),
      ]);
}

/// Carte mémoire retournée autour de son axe vertical.
class FlipCard extends StatefulWidget {
  const FlipCard({super.key, required this.question, required this.answer});
  final String question, answer;
  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final turn = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 480));
  bool back = false;

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  void flip() {
    setState(() => back = !back);
    if (MediaQuery.disableAnimationsOf(context)) {
      turn.value = back ? 1 : 0;
    } else if (back) {
      turn.forward();
    } else {
      turn.reverse();
    }
  }

  Widget face(bool answer) {
    final color = answer ? jade : _violet;
    final tone = _tone(context, color);
    return Container(
        constraints: const BoxConstraints(minHeight: 150),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: _tint(context, color),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tone, width: 1.5)),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(answer ? 'Réponse' : 'Question',
                  style: TextStyle(
                      color: tone, fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(answer ? widget.answer : widget.question,
                  style: _reading.copyWith(
                      fontSize: 17, fontWeight: FontWeight.w600)),
            ]));
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final card = AnimatedBuilder(
        animation: turn,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(turn.value);
          final answer = t >= .5;
          return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..rotateY((answer ? t - 1 : t) * math.pi),
              child: face(answer));
        });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
          liveRegion: back,
          child: GestureDetector(
              onTap: flip,
              excludeFromSemantics: true,
              child: still
                  ? card
                  : AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      alignment: Alignment.topCenter,
                      child: card))),
      const SizedBox(height: 12),
      OutlinedButton.icon(
          onPressed: flip,
          icon: const Icon(Icons.flip_rounded),
          label: Text(back ? 'Revoir la question' : 'Retourner la carte')),
    ]);
  }
}

// ---------------------------------------------------------------- Sommaire

class LessonOutline extends StatelessWidget {
  const LessonOutline(
      {super.key,
      required this.blocks,
      required this.seen,
      required this.results,
      required this.onOpen,
      this.current});
  final List<LessonDoc> blocks;
  final Set<String> seen;
  final Map<String, bool> results;
  final int? current;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, b) in blocks.indexed)
          () {
            final style = blockStyle(b['type']);
            final asks = b['data']['answer'] != null && b['type'] != 'card';
            final result = results[b['id']];
            final viewed = seen.contains(b['id']);
            final (icon, state) = asks
                ? switch (result) {
                    true => (Icons.check_circle_rounded, 'Question réussie'),
                    false => (Icons.refresh_rounded, 'Question à revoir'),
                    null => (Icons.help_outline_rounded, 'Question à faire'),
                  }
                : viewed
                    ? (Icons.done_rounded, 'Étape vue')
                    : (Icons.circle_outlined, 'Étape à découvrir');
            return MergeSemantics(
                child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        selected: i == current,
                        selectedTileColor: _tint(context, _violet, .1),
                        leading: Icon(style.icon,
                            color: _tone(context, style.color)),
                        title: Text('${i + 1}. ${style.label}'),
                        subtitle:
                            Text(i == current ? '$state · Tu es ici' : state),
                        trailing: Icon(icon,
                            size: 22,
                            color: _tone(
                                context,
                                result == false
                                    ? _brick
                                    : result == true || viewed && !asks
                                        ? jade
                                        : const Color(0xff4b4a68))),
                        onTap: () => onOpen(i))));
          }(),
      ]);
}

// ---------------------------------------------------------------- Bilan

class LessonReport extends StatelessWidget {
  const LessonReport(
      {super.key,
      required this.score,
      required this.total,
      required this.questions,
      required this.answered,
      required this.right});
  final int score, total, questions, answered, right;

  @override
  Widget build(BuildContext context) {
    final complete = answered == questions;
    final tone =
        _tone(context, complete && right == questions ? jade : _violet);
    final missing = questions - answered;
    final message = !complete
        ? missing == 1
            ? 'Il reste une question à compléter.'
            : 'Il reste $missing questions à compléter.'
        : right == questions
            ? 'Tout est juste. Explique la méthode à un camarade pour la fixer.'
            : right * 2 >= questions
                ? 'La base est là. Reprends les questions signalées ci-dessous.'
                : 'Relis « À retenir », puis réessaie les questions signalées.';
    return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color:
                _tint(context, complete && right == questions ? jade : _violet),
            borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          ExcludeSemantics(
              child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: total == 0 ? 0 : score / total),
                  duration: _motion(context, 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, __) => SizedBox.square(
                      dimension: 72,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox.square(
                            dimension: 64,
                            child: CircularProgressIndicator(
                                value: t,
                                strokeWidth: 7,
                                color: tone,
                                backgroundColor: tone.withValues(alpha: .18))),
                        Text('${(t * 100).round()} %',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                                color: tone,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                      ])))),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Semantics(
                    header: true,
                    child: Text(complete ? 'Ton bilan' : 'Bilan provisoire',
                        style: Theme.of(context).textTheme.titleLarge)),
                const SizedBox(height: 4),
                Text(
                    'Bonnes réponses : $right sur $questions. Points : $score sur $total.'),
                const SizedBox(height: 6),
                Text(message),
              ])),
        ]));
  }
}
