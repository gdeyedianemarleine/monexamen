part of 'tools.dart';

const _cards = [
  (
    'Quelle relation relie U, R et I ?',
    'U = R × I pour un conducteur ohmique.'
  ),
  (
    'Comment trouver une moyenne simple ?',
    'Diviser la somme des valeurs par leur nombre.'
  ),
  ('Quelle est la dérivée de x² ?', 'Pour tout réel x, elle vaut 2x.'),
];
const _formulas = [
  (
    'Loi d’Ohm',
    'U = R × I',
    'Conducteur ohmique. Tension U en volts, résistance R en ohms, courant I en ampères.',
    '20 Ω × 0,3 A = 6 V'
  ),
  (
    'Vitesse moyenne',
    'v = d / t',
    'Distance d en mètres, durée positive t en secondes, vitesse v en m/s.',
    '200 m / 20 s = 10 m/s'
  ),
  (
    'Disque',
    'A = π × r²',
    'Rayon r en mètres, aire A en m² et π ≈ 3,14159.',
    'r = 2 m donne A = 4π m²'
  ),
  (
    'Masse volumique',
    'ρ = m / V',
    'Masse m en kilogrammes, volume V positif en m³, masse volumique ρ en kg/m³.',
    '2 kg / 0,5 m³ = 4 kg/m³'
  ),
];
const _labs = [
  (
    'ohm',
    'Circuit et courant',
    'BEPC • prévoir le courant. Résistance idéale à température constante.'
  ),
  (
    'projectile',
    'Lancer de balle',
    'BAC • comparer des trajectoires sans résistance de l’air.'
  ),
  (
    'derivative',
    'Tangente et dérivée',
    'BAC • interpréter graphiquement une pente sur une fonction modèle.'
  ),
];
const _studies = {
  'Sciences':
      'Mobiliser raisonnement et expérimentation. Explorer physique, sciences du vivant et ingénierie.',
  'Lettres':
      'Interpréter, argumenter et rédiger. Explorer langues, littérature et communication.',
  'Arts':
      'Construire un projet visuel ou sonore. Explorer création, design et musique.',
  'Économie':
      'Analyser des données et des organisations. Explorer économie et gestion.',
};

class _Desk {
  int cardIndex = 0;
  bool flipped = false;
  final due = List<DateTime?>.filled(_cards.length, null);
  final history = <(String, String)>[];
  double x = 1, zoom = 5;
  final strokes = <List<Offset>>[];
  bool restored = false;
  String result = '—';
}

double? _value(String expression, double x) => switch (expression) {
      '1/x' => x == 0 ? null : 1 / x,
      'x²' => x * x,
      'sin(x)' => math.sin(x),
      _ => 2 * x - 1,
    };

class _Plot extends CustomPainter {
  final String expression;
  final double extent, x;
  final Color color;
  const _Plot(this.expression, this.extent, this.x, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final center = size.center(Offset.zero);
    final scale = size.shortestSide / (2 * extent);
    Offset point(double a, double b) => center + Offset(a * scale, -b * scale);
    final p = Paint()
      ..color = Colors.blueGrey.withAlpha(65)
      ..strokeWidth = 1;
    for (int i = -extent.toInt(); i <= extent; i++) {
      canvas.drawLine(
          point(i.toDouble(), extent), point(i.toDouble(), -extent), p);
      canvas.drawLine(
          point(extent, i.toDouble()), point(-extent, i.toDouble()), p);
    }
    p.color = Colors.blueGrey;
    canvas.drawLine(point(0, extent), point(0, -extent), p);
    canvas.drawLine(point(extent, 0), point(-extent, 0), p);
    p
      ..strokeWidth = 2.5
      ..color = color;
    Offset? old;
    for (int i = -300; i <= 300; i++) {
      final a = extent * i / 300;
      final b = _value(expression, a);
      if (b == null) {
        old = null;
        continue;
      }
      final next = point(a, b);
      if (old != null) canvas.drawLine(old, next, p);
      old = next;
    }
    final y = _value(expression, x);
    if (y != null)
      canvas.drawCircle(point(x, y), 5, p..color = Colors.deepOrange);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.x != x ||
      old.expression != expression ||
      old.extent != extent ||
      old.color != color;
}

class _Ink extends CustomPainter {
  final List<List<Offset>> strokes;
  _Ink(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0xff4338ca)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.clipRect(Offset.zero & size);
    Offset scale(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    for (final line in strokes) {
      for (int i = 1; i < line.length; i++) {
        canvas.drawLine(scale(line[i - 1]), scale(line[i]), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Ink old) => true;
}

extension _WorkshopPages on _Panel {
  _Desk get desk => s.desk;
  bool _rememberDesk(SharedPreferences prefs) {
    final current =
        identical(s, _session) || (offline && identical(s, _session.connected));
    if (!current || s.owner != account.id) return false;
    if (s.owner != null) return true;
    try {
      final raw = prefs.getString('student.v2.guest');
      return raw != null &&
          (jsonDecode(raw)['flags'] as List).contains('rememberGuest');
    } catch (_) {
      return false;
    }
  }

  Future<void> restoreDesk() async {
    if (desk.restored) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = _rememberDesk(prefs) ? prefs.getString(s.key('note')) : null;
      if (raw != null) {
        final data = jsonDecode(raw);
        s.values['note'] = data['text'];
        s.values['folder'] = data['folder'];
        for (final line in data['strokes']) {
          desk.strokes.add(
              [for (final p in line) Offset(p[0].toDouble(), p[1].toDouble())]);
        }
      }
    } catch (_) {
      notice = 'La note locale est indisponible.';
    }
    desk.restored = true;
    update();
  }

  Future<void> saveDesk({bool announce = false}) async {
    try {
      final raw = jsonEncode({
        'folder': getValue('folder', 'Sciences'),
        'text': getValue('note'),
        'strokes': [
          for (final line in desk.strokes)
            [
              for (final p in line) [p.dx, p.dy]
            ]
        ]
      });
      final prefs = await SharedPreferences.getInstance();
      if (!_rememberDesk(prefs)) {
        if (mounted && announce) {
          report(offline
              ? 'Note temporaire. Dans Préférences, active la mémorisation des notes, puis enregistre la fiche.'
              : 'Note en mémoire uniquement. Active la mémorisation du mode invité dans ton profil pour la conserver.');
        }
        return;
      }
      final ok = await prefs.setString(s.key('note'), raw);
      if (!ok) throw Exception();
      if (announce) report('Texte et dessin enregistrés localement.');
    } catch (_) {
      report('Note conservée en mémoire seule.');
    }
  }

  /// Hors de cette plage, cinq décimales afficheraient 0, -0 ou un exposant
  /// tronqué. Les résidus de sin et cos sont inférieurs à 1e-12.
  String _shown(num value) {
    final size = value.abs();
    if (size < 1e-12) return '0';
    if (size >= 1e-3 && size < 1e15) return _format(value);
    final parts = value.toStringAsExponential(5).split('e');
    final power = int.parse(parts[1]);
    return '${_format(double.parse(parts[0]))} × 10^$power';
  }

  void calculate() {
    final op = getValue('op', '+');
    final a = _number(getValue('a'));
    final b = _number(getValue('b'));
    final unary = ['√', 'sin', 'cos'].contains(op);
    if (a == null || (!unary && b == null)) {
      report('Saisis des nombres valides.');
      return;
    }
    if (op == '÷' && b == 0) {
      report('Division impossible. Le diviseur doit être différent de zéro.');
      return;
    }
    if (op == '√' && a < 0) {
      report('La racine carrée réelle exige un nombre positif ou nul.');
      return;
    }
    final angle =
        getValue('angle', 'Degrés') == 'Degrés' ? a * math.pi / 180 : a;
    final answer = switch (op) {
      '+' => a + b!,
      '−' => a - b!,
      '×' => a * b!,
      '÷' => a / b!,
      '√' => math.sqrt(a),
      'sin' => math.sin(angle),
      'cos' => math.cos(angle),
      _ => math.pow(a, b!),
    };
    if (!answer.isFinite) {
      report('Résultat hors du domaine réel ou trop grand.');
      return;
    }
    final formula =
        unary ? '$op(${_shown(a)})' : '${_shown(a)} $op ${_shown(b!)}';
    desk.result = _shown(answer);
    desk.history.insert(0, (formula, desk.result));
    notice = '';
    update();
  }

  List<Widget> workshopPages() {
    final d = desk;
    switch (id) {
      case 81:
        final index = d.cardIndex;
        final current = _cards[index];
        return [
          card([
            title('Carte ${index + 1} / ${_cards.length}'),
            AnimatedSwitcher(
                duration: motion(280),
                child: Text(d.flipped ? current.$2 : current.$1,
                    key: ValueKey((index, d.flipped)),
                    style: const TextStyle(fontSize: 22, height: 1.4))),
            if (d.due[index] != null)
              text('Prochaine révision · ${_date(d.due[index]!)}'),
            button('Retourner', () {
              d.flipped = !d.flipped;
              update();
            }, primary: true),
            if (d.flipped)
              row([
                for (final days in [1, 3, 7])
                  button(
                      '${days == 1 ? "À revoir" : days == 3 ? "Correct" : "Facile"} · $days j',
                      () {
                    d.due[index] = DateTime.now().add(Duration(days: days));
                    d.flipped = false;
                    d.cardIndex = (index + 1) % _cards.length;
                    update();
                  })
              ])
          ])
        ];
      case 82:
        return [
          card([
            title('Électricité'),
            text(
                'Plan interactif · appuie sur un nœud pour ouvrir sa branche.'),
            for (final item in [
              ('Tension U', 'Voltmètre en dérivation • unité V'),
              ('Courant I', 'Ampèremètre en série • unité A'),
              ('Résistance R', 'Ohmmètre hors tension • unité Ω')
            ])
              ExpansionTile(title: Text(item.$1), children: [
                text(item.$2),
                link(86, 'Observer au laboratoire')
              ]),
            choices('mapSize', ['100 %', '125 %', '150 %']),
            Text('U\n↓\nR × I',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 24 *
                        int.parse(
                            getValue('mapSize', '100 %').split(' ').first) /
                        100)),
            button('Recentrer', () => put('mapSize', '100 %'))
          ])
        ];
      case 83:
        final results = _formulas.where((f) => f
            .toString()
            .toLowerCase()
            .contains(getValue('formula').toLowerCase()));
        return [
          input('formula', 'Nom, symbole ou unité', live: true),
          if (results.isEmpty) text('Aucune formule trouvée.'),
          for (final f in results)
            card([
              title(f.$1),
              big(f.$2),
              text(f.$3),
              text(f.$4),
              row([link(31, 'Exercice'), link(84)])
            ])
        ];
      case 84:
        final unary = ['√', 'sin', 'cos'].contains(getValue('op'));
        return [
          card([
            big(d.result),
            choices('angle', ['Degrés', 'Radians']),
            input('a', 'Nombre A'),
            choices('op', ['+', '−', '×', '÷', '^', '√', 'sin', 'cos']),
            if (!unary) input('b', 'Nombre B'),
            button('Calculer', calculate, primary: true),
            text('Arrondi à cinq décimales.'),
            if (d.history.isNotEmpty) title('Réutiliser un résultat'),
            for (final h in d.history.take(8))
              button('${h.$1} = ${h.$2}', () => put('a', h.$2))
          ])
        ];
      case 85:
        final expression = getValue('expression', '1/x');
        final y = _value(expression, d.x);
        return [
          card([
            title('y = $expression'),
            choices('expression', ['1/x', 'x²', '2x − 1', 'sin(x)']),
            AspectRatio(
                aspectRatio: 1,
                child: CustomPaint(
                    painter: _Plot(expression, d.zoom, d.x, accent))),
            text(
                'x = ${_format(d.x)} • y = ${y == null ? "non défini" : _format(y)}'),
            Slider(
                min: -d.zoom,
                max: d.zoom,
                divisions: d.zoom.toInt() * 10,
                value: d.x,
                onChanged: (x) {
                  d.x = (x * 5).round() / 5;
                  update();
                }),
            text('Domaine affiché · −${_format(d.zoom)} à ${_format(d.zoom)}'),
            Slider(
                min: 2,
                max: 10,
                divisions: 8,
                value: d.zoom,
                onChanged: (z) {
                  d.zoom = z;
                  d.x = d.x.clamp(-z, z).toDouble();
                  update();
                }),
            if (expression == '1/x')
              text(
                  'Fonction non définie en zéro. Les deux branches sont séparées.')
          ])
        ];
      case 86:
        return [
          for (final lab in _labs)
            card([
              title(lab.$2),
              text(lab.$3),
              button('Ouvrir l’expérience', () {
                put('lab', lab.$1);
                go(87);
              }, primary: true)
            ]),
          link(152, 'Tous les laboratoires')
        ];
      case 87:
        final model = getValue('lab', 'ohm');
        return [
          input('hypothesis$model', 'Mon hypothèse', lines: 2),
          ScienceLab(model: model),
          link(86)
        ];
      case 88:
        if (!d.restored) return [text('Ouverture du cahier…')];
        return [
          card([
            title('Ma fiche personnelle'),
            if (offline) ...[
              text(
                  'Ta fiche reste temporaire si tu n’as pas activé la mémorisation des notes sur cet appareil.'),
              link(13, 'Préférences de stockage'),
            ],
            choices('folder', ['Sciences', 'Langues', 'Autres'],
                onChange: (_) => saveDesk()),
            input('note', 'Mes annotations',
                lines: 4, onChange: (_) => saveDesk()),
            text('Dessine dans le cadre ci-dessous.'),
            LayoutBuilder(builder: (_, bounds) {
              Offset normal(Offset p) =>
                  Offset(p.dx / bounds.maxWidth, p.dy / 180);
              return GestureDetector(
                  onPanStart: (e) {
                    d.strokes.add([normal(e.localPosition)]);
                  },
                  onPanUpdate: (e) {
                    if (d.strokes.isNotEmpty)
                      d.strokes.last.add(normal(e.localPosition));
                    update();
                  },
                  onPanEnd: (_) => saveDesk(),
                  child: ColoredBox(
                      color: const Color(0xffeff2ff),
                      child: CustomPaint(
                          size: Size(bounds.maxWidth, 180),
                          painter: _Ink(d.strokes))));
            }),
            row([
              button(
                  'Annuler le trait',
                  d.strokes.isEmpty
                      ? null
                      : () {
                          d.strokes.removeLast();
                          update();
                          saveDesk();
                        }),
              button('Enregistrer', () => saveDesk(announce: true),
                  primary: true)
            ])
          ])
        ];
      case 89:
        final left = getValue('majorA', 'Sciences'),
            right = getValue('majorB', 'Lettres');
        return [
          text(
              'Pistes de réflexion sans garantie d’admission. Vérifie les critères auprès de ton établissement.'),
          input('goals', 'Mes centres d’intérêt'),
          title('Première piste'),
          choices('majorA', _studies.keys.toList()),
          title('Seconde piste'),
          choices('majorB', ['Lettres', 'Sciences', 'Arts', 'Économie']),
          if (left == right)
            text('Choisis deux pistes distinctes.')
          else
            for (final k in [left, right]) card([title(k), text(_studies[k]!)]),
          link(88, 'Noter ma réflexion')
        ];
      default:
        final query = getValue('global').trim().toLowerCase();
        final area = getValue('area', 'Tout');
        String localName(int n) {
          if (!offline) return catalog.titles[n - 1];
          return helpLabels[n] ??
              familyLabels[n] ??
              reviewLabels[n] ??
              schoolLabels[n] ??
              auditLabels[n] ??
              offlineLabels[n] ??
              catalog.titles[n - 1];
        }
        final books = (library ?? <_Doc>[]).where((doc) =>
            area != 'Ateliers' &&
            query.isNotEmpty &&
            _normal('${doc["title"]} ${doc["subject"]} ${doc["skill"]}')
                .contains(_normal(query)));
        final hits = [
          for (int i = 0; i < catalog.titles.length; i++)
            if ((area == 'Tout' ||
                    (area == 'Ateliers' && i >= 80 && i < 90) ||
                    (area == 'Cours' && i >= 20 && i < 30)) &&
                ('e${(i + 1).toString().padLeft(3, "0")} ${localName(i + 1)}')
                    .toLowerCase()
                    .contains(query))
              i + 1
        ];
        return [
          input('global', 'Rechercher un écran ou son numéro', live: true),
          choices('area', ['Tout', 'Cours', 'Ateliers']),
          text('${hits.length + books.length} résultat(s)'),
          for (final book in books)
            ListTile(
                title: Text(book['title']),
                subtitle: Text('${book["subject"]} • ${book["level"]}'),
                trailing: const Icon(Icons.school_outlined),
                onTap: () {
                  this.chooseSubject(book['subject']);
                  s.values['level'] = book['level'];
                  this.forward(book['title']);
                }),
          if (query.isEmpty) row([link(81), link(86), link(151, 'Leçons')]),
          for (final n in hits)
            if (n != 90)
              ListTile(
                  title: Text(localName(n)),
                  subtitle: Text('E${n.toString().padLeft(3, "0")}'),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: () => go(n))
        ];
    }
  }
}
