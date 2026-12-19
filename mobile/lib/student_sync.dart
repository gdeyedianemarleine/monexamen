part of 'student.dart';

// Keep this projection separate from the full local snapshot. In particular,
// login fields, user-authored notes, agenda and drafts must never be uploaded.
extension _ProgressSnapshot on _Session {
  _Doc exportProgress() => {
        'schema': 1,
        'diagnostic': diagnostic,
        'quizzes': {
          for (final e in quizzes.entries)
            if (e.value.isNotEmpty) e.key: e.value
        },
        'results': [for (final score in results) score.json],
        'attempts': [for (final attempt in attempts) attempt.json],
        'exams': [for (final exam in exams) exam.json],
        'pages': {
          for (final e in values.entries)
            if (e.key.startsWith('page:')) e.key: e.value
        }
      };

  // Validate all records in a detached instance before touching local results.
  _Session checkedProgress(_Doc data) {
    void check(bool ok) {
      if (!ok) throw const FormatException();
    }

    void courseKey(String key) {
      final parts = jsonDecode(key);
      check(parts is List &&
          parts.length == 4 &&
          ['BEPC', 'BAC'].contains(parts[0]) &&
          parts[1] is String &&
          parts[2] is String &&
          parts[3] == 1);
    }

    check(data['schema'] == 1 && data.length == 7);
    final other = _Session(owner);
    other.diagnostic.addAll(List<int>.from(data['diagnostic']));
    check(other.diagnostic.length <= _pretest.length &&
        other.diagnostic.every((v) => v == 0 || v == 1));
    for (final e in (data['quizzes'] as _Doc).entries) {
      courseKey(e.key);
      final points = List<int>.from(e.value);
      check(points.length <= 100 && points.every((p) => p >= 0 && p <= 100));
      other.quizzes[e.key] = points;
    }
    for (final e in Map<String, String>.from(data['pages']).entries) {
      check(e.key.startsWith('page:') &&
          RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(e.value));
      courseKey(e.key.substring(5));
      other.values[e.key] = e.value;
    }
    for (final row in data['results'] as List) {
      final score = _QuizScore.read(row);
      check(['BEPC', 'BAC'].contains(score.exam) &&
          score.points >= 0 &&
          score.max > 0 &&
          score.points <= score.max);
      other.results.add(score);
    }
    for (final row in data['attempts'] as List) {
      final a = _Attempt.read(row);
      final q = a.item;
      check(a.seconds >= 0 &&
          q.options.length >= 2 &&
          q.options.length <= 6 &&
          q.steps.length == 3);
      check(a.picks.isNotEmpty &&
          q.answers.isNotEmpty &&
          {...a.picks, ...q.answers}
              .every((i) => i >= 0 && i < q.options.length));
      check(a.correct ==
          (a.picks.length == q.answers.length &&
              a.picks.containsAll(q.answers)));
      other.attempts.add(a);
    }
    for (final row in data['exams'] as List) {
      final exam = _Exam.read(row);
      check(exam.seconds >= 0 &&
          exam.expected.length == 2 &&
          exam.answers.length == 2 &&
          exam.answers.every((v) => RegExp(r'^-?[0-9]{1,16}$').hasMatch(v)));
      other.exams.add(exam);
    }
    return other;
  }

  Future<bool> restoreProgress(_Session restored, int version) async {
    await _writes;
    final prefs = _prefs;
    if (!current || prefs == null || unreadable) return false;
    final merged = _snapshot();
    final progress = restored.exportProgress();
    for (final field in [
      'diagnostic',
      'quizzes',
      'attempts',
      'results',
      'exams'
    ]) {
      merged[field] = progress[field];
    }
    merged['values'] = {
      for (final e in (merged['values'] as Map).entries)
        if (!e.key.startsWith('page:')) e.key: e.value,
      ...restored.values,
    };
    merged['cloudVersion'] = version;
    merged['focus'] =
        restored.attempts.isEmpty ? 0 : restored.attempts.length - 1;
    // A single preferences write avoids partially replacing the local record.
    return prefs.setString(storageKey, jsonEncode(merged));
  }
}

extension _ProgressUI on _StudentState {
  Widget progressControls() => panel('Sauvegarde des progrès',
      'Version connue sur cet appareil · ${s.cloudVersion}. Aucun transfert automatique. Le profil, les notes et les brouillons restent ici.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        action('Sauvegarder mes progrès',
            busy ? null : () => syncProgress(upload: true)),
        const SizedBox(height: 8),
        action('Restaurer mes progrès',
            busy ? null : () => syncProgress(upload: false),
            secondary: true),
        const SizedBox(height: 8),
        action('Supprimer la sauvegarde distante',
            busy ? null : () => syncProgress(upload: false, delete: true),
            secondary: true),
        if (syncStatus.isNotEmpty)
          Semantics(liveRegion: true, child: Text(syncStatus)),
      ]));

  Future<bool> confirmTransfer(
      String title, String message, String button) async {
    final accepted = await missionDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(title),
                scrollable: true,
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(button))
                ]));
    return accepted == true && mounted && s.current;
  }

  Future<void> syncProgress({required bool upload, bool delete = false}) async {
    if (busy || s.owner == null || !s.current) return;
    busy = true;
    syncStatus = '';
    refresh(save: false);
    try {
      if (s.failed || s.unreadable) {
        syncStatus = 'Stockage local indisponible. Aucun transfert effectué.';
        return;
      }
      _Doc? body;
      if (upload) {
        if (!await confirmTransfer(
            'Envoyer mes résultats ?',
            'J’accepte d’envoyer à mon compte le diagnostic, les repères de lecture, les scores des quiz, les questions et réponses des exercices, les réponses numériques de composition, les dates et les durées. Cet envoi remplacera ma sauvegarde distante précédente.',
            'Accepter et envoyer')) return;
        final data = s.exportProgress();
        s.checkedProgress(data);
        body = {'version': s.cloudVersion, 'data': data};
        if (utf8.encode(jsonEncode(body)).length > 256 * 1024) {
          syncStatus =
              'Sauvegarde trop volumineuse (limite de 256 Kio). Aucun envoi.';
          return;
        }
      }
      final response = await account.progress(body: body);
      if (!mounted || !s.current) return;
      if (response.statusCode != 200) {
        syncStatus = switch (response.statusCode) {
          401 || 403 => 'Accès refusé. Reconnecte-toi avant de réessayer.',
          409 =>
            'Une autre version existe sur le serveur. Copie tes résultats locaux avant de restaurer la version distante.',
          413 => 'Sauvegarde trop volumineuse (limite de 256 Kio).',
          _ =>
            'Le serveur n’a pas confirmé le transfert. Tes résultats restent sur cet appareil.',
        };
        return;
      }
      final payload = jsonDecode(utf8.decode(response.bodyBytes)) as _Doc;
      final version = payload['version'] as int;
      final data = payload['data'] as _Doc;
      if (version < 0) throw const FormatException();
      if (!upload && data.isEmpty) {
        s.cloudVersion = version;
        await s.save();
        syncStatus = 'Aucune sauvegarde sur ce compte.';
        return;
      }
      if (version <= 0 || upload && version != s.cloudVersion + 1)
        throw const FormatException();
      if (delete) {
        if (!await confirmTransfer(
            'Supprimer la version $version du serveur ?',
            'Cette opération est définitive. Les résultats de cet appareil et le compte sont conservés. Seul le numéro de version restera pour prévenir les conflits.',
            'Confirmer la suppression')) return;
        final deleted = await account
            .progress(body: {'version': version, 'data': <String, dynamic>{}});
        if (!mounted || !s.current) return;
        if (deleted.statusCode != 200) {
          syncStatus = deleted.statusCode == 409
              ? 'Une nouvelle version existe. Vérifie-la avant de supprimer.'
              : 'Suppression non confirmée. Vérifie ta connexion et réessaie.';
          return;
        }
        final reply = jsonDecode(utf8.decode(deleted.bodyBytes)) as _Doc;
        if (reply['version'] != version + 1 ||
            (reply['data'] as _Doc).isNotEmpty) throw const FormatException();
        s.cloudVersion = version + 1;
        await s.save();
        syncStatus =
            'Sauvegarde distante supprimée. Résultats locaux conservés.';
        return;
      }
      final remote = s.checkedProgress(data);
      if (upload) {
        s.cloudVersion = version;
        await s.save();
        syncStatus = s.failed
            ? 'Sauvegarde distante effectuée. Version locale non enregistrée.'
            : 'Sauvegarde confirmée · version $version.';
        return;
      }
      if (!await confirmTransfer(
          'Restaurer la version $version ?',
          'Sur le serveur · ${remote.results.length} quiz terminés, ${remote.attempts.length} essais, ${remote.exams.length} compositions.\nSur cet appareil · ${s.results.length} quiz terminés, ${s.attempts.length} essais, ${s.exams.length} compositions.\n\nLes résultats, le diagnostic et les repères de lecture locaux seront remplacés sans fusion. Tes notes et tes réglages seront conservés.',
          'Remplacer mes résultats')) return;
      if (!await s.restoreProgress(remote, version)) {
        syncStatus =
            'Impossible d’enregistrer la restauration sur cet appareil.';
        return;
      }
      if (mounted && s.current) {
        notice('Résultats restaurés · version $version.');
        _activeSession = null;
        resetRoutes(11);
      }
    } on TimeoutException {
      syncStatus =
          'Délai dépassé. Vérifie la sauvegarde distante avant un nouvel envoi.';
    } on ClientException {
      syncStatus =
          'Connexion indisponible. Vérifie ta connexion puis réessaie.';
    } on StateError {
      syncStatus = 'Session interrompue. Reconnecte-toi.';
    } catch (_) {
      syncStatus =
          'Sauvegarde incompatible ou indisponible. Aucune restauration appliquée.';
    } finally {
      busy = false;
      if (mounted) refresh(save: false);
    }
  }
}
