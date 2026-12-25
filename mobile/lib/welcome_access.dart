part of 'welcome.dart';

enum _Intent { login, register, recover }

class _AccessForm extends StatefulWidget {
  final ValueChanged<String?> onSuccess;
  final VoidCallback onTour;
  final _Intent initial;
  const _AccessForm(
      {required this.initial, required this.onSuccess, required this.onTour});
  @override
  State<_AccessForm> createState() => _AccessFormState();
}

class _AccessFormState extends State<_AccessForm> {
  late _Intent mode = widget.initial;
  final alias = TextEditingController();
  final password = TextEditingController();
  final repeat = TextEditingController();
  final code = TextEditingController();
  bool busy = false, visible = false;
  String? error;
  bool get login => mode == _Intent.login;
  bool get register => mode == _Intent.register;
  bool get recover => mode == _Intent.recover;

  void clearSensitive() {
    password.clear();
    repeat.clear();
    code.clear();
    visible = false;
  }

  @override
  void dispose() {
    for (final field in [alias, password, repeat, code]) {
      field.dispose();
    }
    super.dispose();
  }

  void change(_Intent value) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      clearSensitive();
      error = null;
      mode = value;
    });
  }

  String? validate() {
    if (!RegExp(r'^[A-Za-z0-9_-]{3,32}$').hasMatch(alias.text.trim())) {
      return 'Utilise 3 à 32 lettres sans accent, chiffres, tirets ou traits bas pour ton pseudonyme.';
    }
    if (recover &&
        (code.text.trim().isEmpty || code.text.trim().length > 128)) {
      return 'Saisis le code de récupération de ce compte.';
    }
    final size = password.text.runes.length;
    if (size < 10 || size > 128 || password.text.trim().isEmpty) {
      return 'Le mot de passe doit compter entre 10 et 128 caractères.';
    }
    if (!login && password.text != repeat.text) {
      return 'Les deux mots de passe sont différents.';
    }
    return null;
  }

  Future<void> submit() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final issue = validate();
    if (issue != null) {
      setState(() => error = issue);
      return;
    }
    final name = alias.text.trim();
    final secret = password.text;
    final oldCode = code.text.trim();
    setState(() {
      busy = true;
      error = null;
      visible = false;
    });
    try {
      String? issued;
      switch (mode) {
        case _Intent.login:
          await account.login(name, secret);
        case _Intent.register:
          issued = await account.register(name, secret);
        case _Intent.recover:
          issued = await account.recover(name, oldCode, secret);
      }
      if (!mounted) return;
      clearSensitive();
      widget.onSuccess(issued);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = e is Exception &&
                e is! TimeoutException &&
                e is! ClientException &&
                e is! FormatException
            ? e.toString().replaceFirst('Exception: ', '')
            : 'Impossible de joindre le service. Vérifie ta connexion et réessaie.';
      });
    }
  }

  Widget field(TextEditingController controller, String label, IconData icon,
          {bool mask = false, bool last = false, String? hint}) =>
      TextField(
          key: ObjectKey(controller),
          controller: controller,
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          autofillHints: null,
          textCapitalization: TextCapitalization.none,
          keyboardType:
              mask ? TextInputType.visiblePassword : TextInputType.text,
          obscureText: mask && (controller == code || !visible),
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => submit() : null,
          decoration: InputDecoration(
            labelText: label,
            helperText: hint,
            helperMaxLines: 3,
            prefixIcon: Icon(icon, size: 22),
            suffixIcon: controller == password
                ? IconButton(
                    tooltip: visible
                        ? 'Masquer le mot de passe'
                        : 'Afficher le mot de passe',
                    onPressed:
                        busy ? null : () => setState(() => visible = !visible),
                    icon: Icon(visible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined))
                : null,
          ));

  @override
  Widget build(BuildContext context) => _Sheet(art: recover ? 2 : 0, children: [
        Align(alignment: Alignment.centerLeft, child: _brand()),
        const SizedBox(height: 2),
        _heading(login
            ? 'Heureux de te revoir !'
            : register
                ? 'Crée ton compte'
                : 'Retrouve ton compte'),
        _copy(login
            ? 'Connecte-toi pour reprendre tes révisions.'
            : register
                ? 'Choisis un pseudonyme, sans nom réel ni coordonnées. Ton profil d’examen sera associé à ton compte.'
                : 'Utilise le code que tu as gardé. Après la modification, tu recevras un nouveau code.'),
        field(alias, 'Pseudonyme', Icons.alternate_email_rounded,
            hint: register
                ? '3 à 32 caractères · lettres sans accent, chiffres, - ou _'
                : null),
        if (recover)
          field(code, 'Code de récupération', Icons.key_outlined, mask: true),
        field(password, recover ? 'Nouveau mot de passe' : 'Mot de passe',
            Icons.lock_outline_rounded,
            mask: true,
            last: login,
            hint: login ? null : '10 à 128 caractères'),
        if (!login)
          field(
              repeat, 'Confirme le mot de passe', Icons.verified_user_outlined,
              mask: true, last: true),
        if (login)
          Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: busy ? null : () => change(_Intent.recover),
                  child: const Text('Mot de passe oublié ?'))),
        if (error != null) _notice(error!),
        _cta(
            login
                ? 'Se connecter'
                : register
                    ? 'Créer mon compte'
                    : 'Changer mon mot de passe',
            submit,
            busy: busy),
        if (login) ...[
          OutlinedButton(
              onPressed: busy ? null : () => change(_Intent.register),
              child: const Text('Créer un compte')),
          TextButton(
              onPressed: busy ? null : widget.onTour,
              child: const Text('Revoir la visite')),
        ] else
          TextButton.icon(
              onPressed: busy ? null : () => change(_Intent.login),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Retour à la connexion')),
      ]);
}

class _RecoveryCard extends StatefulWidget {
  final String code;
  final VoidCallback onDone;
  const _RecoveryCard({required this.code, required this.onDone});
  @override
  State<_RecoveryCard> createState() => _RecoveryCardState();
}

class _RecoveryCardState extends State<_RecoveryCard> {
  bool saved = false;
  String? message;
  Future<void> copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.code));
      if (mounted)
        setState(() => message =
            'Code copié. Conserve-le en lieu sûr puis vide le presse-papiers.');
    } catch (_) {
      if (mounted)
        setState(() => message =
            'Sélectionne le code pour le copier ou note-le sur papier.');
    }
  }

  @override
  Widget build(BuildContext context) => _Sheet(children: [
        _brand(),
        _heading('Garde ton code de récupération'),
        _copy(
            'Ce code privé te permettra de changer ton mot de passe si tu l’oublies. Il ne sera affiché qu’ici. Ne le partage avec personne.'),
        if (widget.code.isEmpty) ...[
          _notice(
              'Le serveur n’a pas renvoyé de code. Contacte l’assistance après ta connexion.'),
          _cta('Continuer', widget.onDone),
        ] else ...[
          Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: _fog, borderRadius: BorderRadius.circular(20)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(account.alias ?? '',
                        style: const TextStyle(
                            color: _purple, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SelectableText(widget.code,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3)),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                        onPressed: copy,
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('Copier le code')),
                  ])),
          if (message != null)
            Semantics(liveRegion: true, child: _copy(message!)),
          CheckboxListTile(
              value: saved,
              onChanged: (v) => setState(() => saved = v ?? false),
              activeColor: _purple,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('J’ai conservé mon code en lieu sûr.')),
          _cta('Continuer', saved ? widget.onDone : null),
        ]
      ]);
}

class StudyChoice extends StatefulWidget {
  final VoidCallback onDone;
  const StudyChoice({super.key, required this.onDone});
  @override
  State<StudyChoice> createState() => _StudyChoiceState();
}

class _StudyChoiceState extends State<StudyChoice> {
  late String exam = study.exam;
  late String series = study.series;
  bool busy = false;
  String? error;
  bool get valid =>
      exam == 'BEPC' || (exam == 'BAC' && bacSeries.contains(series));

  Future<void> save() async {
    if (!valid || busy || (!offline && account.id == null)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await study.select(exam, exam == 'BAC' ? series : '');
      if (!mounted) return;
      if (study.exam != exam || (exam == 'BAC' && study.series != series))
        throw StateError('Choix non confirmé');
      widget.onDone();
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = offline
              ? 'Enregistrement local indisponible. Vérifie le stockage de cet appareil.'
              : 'Impossible d’enregistrer ton choix. Vérifie ta connexion puis réessaie.';
        });
    }
  }

  Widget examCard(String label, String detail, IconData icon) {
    final selected = exam == label;
    return Semantics(
        selected: selected,
        button: true,
        child: Material(
            color: selected ? _fog : Colors.white,
            shape: RoundedRectangleBorder(
                side: BorderSide(
                    color: selected ? _purple : _line, width: selected ? 2 : 1),
                borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: busy
                    ? null
                    : () => setState(() {
                          exam = label;
                          error = null;
                        }),
                child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(children: [
                      DecoratedBox(
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: label == 'BAC'
                                  ? const LinearGradient(colors: [
                                      Color(0xffe53889),
                                      Color(0xffff834f)
                                    ])
                                  : const LinearGradient(
                                      colors: [Color(0xff8b73ff), _purple])),
                          child: Padding(
                              padding: const EdgeInsets.all(11),
                              child: Icon(icon, color: Colors.white))),
                      const SizedBox(width: 14),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(label,
                                style: const TextStyle(
                                    fontSize: 21,
                                    color: _ink,
                                    fontWeight: FontWeight.w900)),
                            Text(detail,
                                style: const TextStyle(
                                    fontSize: 14, color: _muted)),
                          ])),
                      Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: selected ? _purple : const Color(0xff817d91)),
                    ])))));
  }

  @override
  Widget build(BuildContext context) => _Sheet(art: 2, children: [
        _brand(),
        _heading('Quel examen prépares-tu ?'),
        _copy(offline
            ? 'Sans compte ni paiement. Ton parcours et tes bilans restent sur cet appareil. Tu peux changer de série depuis ton profil.'
            : 'Ce choix personnalise tes révisions. Tu pourras le modifier depuis ton profil.'),
        examCard('BEPC', 'Classe de troisième', Icons.menu_book_rounded),
        examCard('BAC', 'Classe de terminale', Icons.school_outlined),
        if (exam == 'BAC') ...[
          const Text('Choisis ta série',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
          Wrap(spacing: 9, runSpacing: 6, children: [
            for (final value in bacSeries)
              ChoiceChip(
                  label: Text(value),
                  selected: series == value,
                  onSelected:
                      busy ? null : (_) => setState(() => series = value),
                  selectedColor: _purple,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: series == value ? Colors.white : _ink)),
          ]),
        ],
        if (error != null) _notice(error!),
        _cta('Enregistrer mon choix', valid ? save : null, busy: busy),
        if (Navigator.canPop(context))
          TextButton(
              onPressed: busy ? null : () => Navigator.maybePop(context),
              child: const Text('Annuler'))
        else if (!busy && !offline)
          _exit(),
      ]);
}
