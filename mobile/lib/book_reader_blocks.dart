import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'book_figures.dart';
import 'books_model.dart';
import 'design.dart';

const bookMuted = Color(0xff5a5668);
const bookRust = Color(0xff9a3a08);
const bookText = TextStyle(color: ink, fontSize: 17, height: 1.58);

typedef Term = ({String word, String meaning});

class BookHeading extends StatelessWidget {
  const BookHeading(this.text, {super.key, this.size = 21});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
      header: true,
      child: WholeWords(text,
          style: TextStyle(
              color: ink,
              fontSize: size,
              height: 1.2,
              letterSpacing: -.4,
              fontWeight: FontWeight.w800)));
}

/// Titre qui rétrécit plutôt que de couper un mot au milieu, quand le texte
/// est agrandi sur un petit écran.
class WholeWords extends StatelessWidget {
  const WholeWords(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        final full = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(
            textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1);
        var widest = 0.0;
        // Un trait d’union permet déjà d’aller à la ligne.
        for (final word in text.split(RegExp(r'[ \n]|(?<=-)'))) {
          painter
            ..text = TextSpan(text: word, style: full)
            ..layout();
          widest = math.max(widest, painter.width);
        }
        painter.dispose();
        final fits = widest <= box.maxWidth;
        final size = style.fontSize!;
        return Text(text,
            style: style,
            textScaler: fits
                ? scaler
                : TextScaler.linear(
                    scaler.scale(size) / size * (box.maxWidth - 1) / widest));
      });
}

Future<void> showTerm(BuildContext context, Term term) =>
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (_) => SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Glossaire',
                          style: TextStyle(
                              color: iris, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      BookHeading(term.word),
                      const SizedBox(height: 8),
                      Text(term.meaning, style: bookText),
                    ]))));

/// Repère la première occurrence de chaque mot du glossaire dans une page.
class TermFinder {
  TermFinder(this.terms);
  final List<Term> terms;
  final _used = <int>{};
  final _known = <String, List<(int, int, Term)>>{};

  /// Un texte déjà vu garde ses liens si la page se redessine.
  List<(int, int, Term)> find(String text) =>
      _known.putIfAbsent(text, () => _find(text));

  List<(int, int, Term)> _find(String text) {
    final found = <(int, int, Term)>[];
    for (final (i, term) in terms.indexed) {
      if (_used.contains(i)) continue;
      final match = RegExp(
              r'(?<![\p{L}\p{N}])' +
                  RegExp.escape(term.word) +
                  r'(?:s|x)?(?![\p{L}\p{N}])',
              caseSensitive: false,
              unicode: true)
          .firstMatch(text);
      if (match == null ||
          found.any((f) => match.start < f.$2 && match.end > f.$1)) continue;
      _used.add(i);
      found.add((match.start, match.end, term));
    }
    return found..sort((a, b) => a.$1.compareTo(b.$1));
  }
}

/// Texte dont les mots définis ouvrent leur définition.
class TermText extends StatefulWidget {
  TermText(this.text, TermFinder finder,
      {super.key, this.style = bookText, this.textAlign})
      : links = finder.find(text);
  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final List<(int, int, Term)> links;
  @override
  State<TermText> createState() => _TermTextState();
}

class _TermTextState extends State<TermText> {
  final taps = <TapGestureRecognizer>[];
  void clear() {
    for (final t in taps) {
      t.dispose();
    }
    taps.clear();
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    clear();
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (start, end, term) in widget.links) {
      final tap = TapGestureRecognizer()..onTap = () => showTerm(context, term);
      taps.add(tap);
      spans
        ..add(TextSpan(text: widget.text.substring(at, start)))
        ..add(TextSpan(
            text: widget.text.substring(start, end),
            recognizer: tap,
            style: const TextStyle(
                color: Color(0xff4b2fd0),
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.dotted,
                decorationThickness: 2)));
      at = end;
    }
    spans.add(TextSpan(text: widget.text.substring(at)));
    return Text.rich(TextSpan(children: spans),
        style: widget.style, textAlign: widget.textAlign);
  }
}

/// Étapes numérotées : méthode, solution d’un exemple, corrigé.
class NumberedSteps extends StatelessWidget {
  const NumberedSteps(this.items,
      {super.key, this.tone = iris, this.plain = false});
  final List<String> items;
  final Color tone;

  /// Un filet relie les étapes d’un raisonnement au lieu de les numéroter.
  final bool plain;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, step) in items.indexed)
          Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (plain)
                  Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: ExcludeSemantics(
                          child: Icon(Icons.chevron_right_rounded,
                              size: 21, color: tone)))
                else
                  Container(
                      constraints:
                          const BoxConstraints(minWidth: 27, minHeight: 27),
                      alignment: Alignment.center,
                      width: 27,
                      height: 27,
                      decoration:
                          BoxDecoration(color: tone, shape: BoxShape.circle),
                      child: Text('${i + 1}',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800))),
                SizedBox(width: plain ? 6 : 11),
                Expanded(child: Text(step, style: bookText)),
              ])),
      ]);
}

class _Label extends StatelessWidget {
  const _Label(this.icon, this.kind, this.title, this.tone);
  final IconData icon;
  final String kind, title;
  final Color tone;
  @override
  Widget build(BuildContext context) => Semantics(
      header: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: tone),
        const SizedBox(width: 8),
        Expanded(
            child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: kind,
                      style:
                          TextStyle(color: tone, fontWeight: FontWeight.w800)),
                  if (title.isNotEmpty)
                    TextSpan(
                        text: '  $title',
                        style: const TextStyle(
                            color: ink, fontWeight: FontWeight.w800)),
                ]),
                style: const TextStyle(fontSize: 15.5, height: 1.3)))
      ]));
}

/// Un bloc du cours, avec la mise en page propre à son type.
class BookBlockView extends StatelessWidget {
  const BookBlockView(this.block, this.finder, {super.key});
  final BookBlock block;
  final TermFinder finder;

  @override
  Widget build(BuildContext context) {
    final b = block;
    Widget column(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    const gap = SizedBox(height: 10);
    switch (b.type) {
      case 'definition':
        return Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 0, 4),
            decoration: const BoxDecoration(
                border: Border(left: BorderSide(color: iris, width: 4))),
            child: column([
              _Label(Icons.bookmark_rounded, 'Définition', b.title, iris),
              const SizedBox(height: 6),
              TermText(b.text, finder)
            ]));
      case 'propriete':
        return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xfff1faf8),
                border: Border.all(color: jade, width: 1.6),
                borderRadius: BorderRadius.circular(16)),
            child: column([
              _Label(Icons.verified_outlined, 'Propriété', b.title, jade),
              const SizedBox(height: 8),
              TermText(b.text, finder,
                  style: bookText.copyWith(fontWeight: FontWeight.w600))
            ]));
      case 'formule':
        return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
                color: const Color(0xfff0edff),
                borderRadius: BorderRadius.circular(20)),
            child: column([
              Semantics(
                  header: true,
                  child: Text(b.title.isEmpty ? 'Formule' : b.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Color(0xff4b2fd0),
                          fontSize: 15,
                          fontWeight: FontWeight.w700))),
              const SizedBox(height: 10),
              Text(b.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: ink,
                      fontSize: 23,
                      height: 1.35,
                      fontWeight: FontWeight.w700)),
              if (b.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xffcfc6f6)),
                const SizedBox(height: 10),
                for (final i in b.items)
                  Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(i,
                          textAlign: TextAlign.center,
                          style: bookText.copyWith(fontSize: 15.5)))
              ]
            ]));
      case 'methode':
        return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xfff5f5fa),
                borderRadius: BorderRadius.circular(20)),
            child: column([
              _Label(Icons.format_list_numbered_rounded, 'Méthode', b.title,
                  const Color(0xff4b2fd0)),
              gap,
              if (b.text.isNotEmpty) ...[TermText(b.text, finder), gap],
              NumberedSteps(b.items)
            ]));
      case 'exemple':
        return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
            foregroundDecoration: BoxDecoration(
                border: Border.all(color: edge, width: 1.5),
                borderRadius: BorderRadius.circular(20)),
            child: column([
              Container(
                  color: const Color(0xffeef2fb),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: column([
                    _Label(Icons.edit_outlined, 'Exemple résolu', b.title,
                        const Color(0xff24408f)),
                    const SizedBox(height: 8),
                    Text(b.text, style: bookText)
                  ])),
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
                  child: column([
                    const Text('Solution',
                        style: TextStyle(
                            color: Color(0xff24408f),
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    NumberedSteps(b.items,
                        plain: true, tone: const Color(0xff24408f))
                  ]))
            ]));
      case 'attention':
        return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xfffff6e0),
                borderRadius: BorderRadius.circular(16)),
            child: column([
              _Label(
                  Icons.warning_amber_rounded, 'Attention', b.title, bookRust),
              const SizedBox(height: 6),
              TermText(b.text, finder)
            ]));
      case 'liste':
        return column([
          if (b.title.isNotEmpty) ...[
            BookHeading(b.title, size: 17.5),
            const SizedBox(height: 6)
          ],
          if (b.text.isNotEmpty) ...[
            TermText(b.text, finder),
            const SizedBox(height: 6)
          ],
          for (final item in b.items)
            Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                          padding: EdgeInsets.fromLTRB(4, 11, 12, 0),
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  color: iris, shape: BoxShape.circle),
                              child: SizedBox.square(dimension: 7))),
                      Expanded(child: TermText(item, finder))
                    ]))
        ]);
      case 'tableau':
        return column([
          if (b.title.isNotEmpty) ...[
            BookHeading(b.title, size: 17.5),
            const SizedBox(height: 8)
          ],
          BookTable(b.rows),
          if (b.text.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(b.text,
                style: bookText.copyWith(color: bookMuted, fontSize: 15))
          ]
        ]);
      case 'figure':
        return Container(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
            decoration: BoxDecoration(
                color: const Color(0xfffbfbfe),
                border: Border.all(color: edge),
                borderRadius: BorderRadius.circular(20)),
            child: column([
              if (b.title.isNotEmpty) ...[
                BookHeading(b.title, size: 17),
                const SizedBox(height: 12)
              ],
              BookFigureView(b.figure!),
              const SizedBox(height: 12),
              Text(b.text,
                  style: bookText.copyWith(
                      color: bookMuted, fontSize: 15, height: 1.45))
            ]));
      default:
        return column([
          if (b.title.isNotEmpty) ...[
            BookHeading(b.title, size: 17.5),
            const SizedBox(height: 5)
          ],
          if (b.text.contains('\n'))
            _Lines(b.text, finder)
          else
            TermText(b.text, finder),
        ]);
    }
  }
}

/// Poème ou scène : chaque ligne reste distincte, même quand elle se replie.
class _Lines extends StatelessWidget {
  const _Lines(this.text, this.finder);
  final String text;
  final TermFinder finder;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.fromLTRB(16, 2, 0, 2),
      decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: Color(0xffcfc6f6), width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final line in text.split('\n'))
          if (line.trim().isEmpty)
            const SizedBox(height: 16)
          else
            Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: TermText(line, finder,
                    style: bookText.copyWith(height: 1.4)))
      ]));
}

/// Tableau qui défile dans son cadre quand il est plus large que la page.
class BookTable extends StatefulWidget {
  const BookTable(this.rows, {super.key});
  final List<List<String>> rows;
  @override
  State<BookTable> createState() => _BookTableState();
}

class _BookTableState extends State<BookTable> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = widget.rows.first.length;
        final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
        final fair = box.maxWidth / columns;
        // Une colonne ne coupe jamais un mot : le tableau défile plutôt.
        final painter = TextPainter(
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context));
        var word = 0.0;
        for (final text in widget.rows.expand((r) => r)) {
          painter
            ..text = TextSpan(
                text: text,
                style: DefaultTextStyle.of(context).style.merge(
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)))
            ..layout();
          word = math.max(word, painter.minIntrinsicWidth);
        }
        painter.dispose();
        final cell = math.max(
            columns <= 2 ? fair : math.max(fair, 158 * scale), word + 26);
        return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
            foregroundDecoration: BoxDecoration(
                border: Border.all(color: edge),
                borderRadius: BorderRadius.circular(16)),
            child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                child: Scrollbar(
                    controller: scroll,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                        controller: scroll,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: box.maxWidth),
                            child: Table(
                                defaultColumnWidth:
                                    const IntrinsicColumnWidth(flex: 1),
                                border: const TableBorder(
                                    horizontalInside: BorderSide(color: edge),
                                    verticalInside: BorderSide(color: edge)),
                                children: [
                                  for (final (r, row) in widget.rows.indexed)
                                    TableRow(
                                        decoration: BoxDecoration(
                                            color: r == 0
                                                ? const Color(0xffece9fb)
                                                : r.isEven
                                                    ? const Color(0xfffafafd)
                                                    : Colors.white),
                                        children: [
                                          for (final text in row)
                                            ConstrainedBox(
                                                constraints: BoxConstraints(
                                                    maxWidth: cell),
                                                child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 12,
                                                        vertical: 10),
                                                    child: Text(text,
                                                        style: TextStyle(
                                                            color: ink,
                                                            fontSize: 15,
                                                            height: 1.4,
                                                            fontWeight: r == 0
                                                                ? FontWeight
                                                                    .w800
                                                                : null))))
                                        ])
                                ]))))));
      });
}
