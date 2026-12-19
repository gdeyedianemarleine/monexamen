// Tous les contenus pédagogiques sont affichés comme du texte, y compris les extraits.
const kinds = ["Cours", "Exercice", "Devoir", "Quiz", "Sujet", "Corrigé"];
const levels = ["BEPC", "BAC"];
const series = [
  "Toutes",
  "A",
  "A1",
  "A2",
  "B",
  "C",
  "D",
  "E",
  "F",
  "F1",
  "F2",
  "F4",
  "GC2",
];
const norm = (s) =>
  String(s ?? "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();

function el(tag, cls = "", ...children) {
  const node = document.createElement(tag);
  node.className = cls;
  node.append(...children);
  return node;
}
function button(text, id, action, cls = "") {
  const b = el("button", cls, text);
  b.type = "button";
  b.id = id;
  b.onclick = action;
  return b;
}
function input(id, type = "text", placeholder = "") {
  const n = el("input");
  Object.assign(n, { id: "bank-" + id, type, placeholder });
  return n;
}
function options(n, values, all = "") {
  n.replaceChildren();
  if (all) n.add(new Option(all, ""));
  for (const item of values) {
    const [label, value] = Array.isArray(item) ? item : [item, item];
    n.add(new Option(label, value));
  }
}
function select(id, values, all) {
  const n = el("select");
  n.id = "bank-" + id;
  options(n, values, all);
  return n;
}
const field = (label, control) => el("label", "", label, control);
const row = (...kids) => el("div", "row", ...kids);
function link(reference) {
  try {
    const u = new URL(reference);
    if (u.protocol === "https:" && !u.username && !u.password) {
      const a = el("a", "bank-link", "Ouvrir sur " + u.hostname + " ↗");
      Object.assign(a, {
        href: u.href,
        target: "_blank",
        rel: "noopener noreferrer",
      });
      return a;
    }
  } catch {
    /* Une référence bibliographique peut être du texte libre. */
  }
  return el("small", "", reference || "Référence non indiquée");
}
function encode(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result.split(",")[1]);
    reader.onerror = reader.onabort = () =>
      reject(Error("Lecture du fichier impossible."));
    reader.readAsDataURL(file);
  });
}

export function mountBank(root, { subjects, request, openDraft, toast }) {
  const app = el("div", "bank");
  const status = el("p", "bank-status");
  status.setAttribute("role", "status");
  const body = el("div", "bank-body");
  const selected = new Set();
  let sources = [],
    papers = null,
    view = "sources",
    limit = 12,
    pending = false,
    loaded = false;
  const tabs = [
    ["sources", "Ressources", "bank-sources"],
    ["papers", "Annales référencées", "bank-papers"],
    ["import", "+ Importer", "bank-import"],
  ].map(([key, label, id]) => button(label, id, () => switchTo(key)));
  app.append(
    el("small", "bank-kicker", "SUPER ADMINISTRATEUR"),
    row(el("h1", "", "Banque pédagogique"), el("div", "bank-tabs", ...tabs)),
    status,
    body,
  );
  root.replaceChildren(app);

  async function run(task, message = "Chargement…") {
    if (pending) return;
    pending = true;
    body.inert = true;
    app.setAttribute("aria-busy", "true");
    tabs.forEach((b) => (b.disabled = true));
    status.textContent = message;
    try {
      await task();
      status.textContent = "";
    } catch (e) {
      status.textContent = e.message || "Action impossible. Réessayez.";
      if (root.contains(app)) toast(status.textContent);
    } finally {
      pending = false;
      tabs.forEach((b) => (b.disabled = false));
      body.inert = false;
      app.removeAttribute("aria-busy");
    }
  }

  const search = input("search", "search", "Titre, notion ou référence");
  const level = select("level", levels, "Tous les examens");
  const subject = select("subject", subjects, "Toutes les disciplines");
  const track = select("series", ["3e", ...series], "Toutes les séries");
  const kind = select("kind", kinds, "Tous les types");
  const year = select("year", [], "Toutes les années");
  const filters = el("div", "bank-filters");
  const results = el("div", "bank-results");
  const total = el("small", "");
  total.setAttribute("aria-live", "polite");
  const rows = el("div", "bank-rows");
  const reset = button(
    "Effacer les filtres",
    "bank-reset",
    () => {
      for (const ctl of [search, level, subject, track, kind, year])
        ctl.value = "";
      limit = 12;
      renderRows();
    },
    "mini",
  );
  for (const ctl of [search, level, subject, track, kind, year])
    ctl.oninput = () => {
      if (ctl === level) track.value = "";
      limit = 12;
      renderRows();
    };
  results.append(filters, row(total, reset), rows);

  const panel = el("section", "bank-panel");
  const mode = select("mode", [
    ["Exercice", "exercice"],
    ["Devoir", "devoir"],
    ["Quiz", "quiz"],
    ["Jeu", "jeu"],
  ]);
  const count = input("count", "number");
  Object.assign(count, { min: 1, max: 10, value: 3, required: true });
  const generate = button(
    "Générer le brouillon →",
    "bank-generate",
    () => {
      if (!count.reportValidity()) return;
      run(async () => {
        const data = await request({
          action: "generate",
          ids: [...selected],
          mode: mode.value,
          count: Number(count.value),
        });
        if (root.contains(app)) openDraft(data.content);
      }, "Création du brouillon…");
    },
    "primary",
  );
  function selection() {
    const chosen = sources.filter((s) => selected.has(s.id));
    generate.disabled = !chosen.length;
    panel.replaceChildren(
      row(
        el("h2", "", "Ma sélection"),
        el("span", "pill", String(chosen.length)),
      ),
      el(
        "p",
        "muted",
        chosen.length
          ? [chosen[0].subject, chosen[0].level].join(" · ")
          : "Sélectionnez des ressources de la même discipline et du même examen.",
      ),
    );
    for (const s of chosen) {
      const remove = button(
        "×",
        "",
        () => {
          selected.delete(s.id);
          renderRows();
        },
        "mini",
      );
      remove.setAttribute("aria-label", "Retirer " + s.title);
      panel.append(el("div", "bank-chosen", el("span", "", s.title), remove));
    }
    if (chosen.length)
      panel.append(
        button(
          "Vider la sélection",
          "bank-clear",
          () => {
            selected.clear();
            renderRows();
          },
          "mini",
        ),
      );
    panel.append(
      field("Activité à créer", mode),
      field("Nombre de questions (1 à 10)", count),
      generate,
      el(
        "small",
        "bank-note",
        "10 ressources et 600 000 caractères au maximum. Vérifiez les réponses, le barème et les droits dans le studio avant de soumettre.",
      ),
    );
  }

  function renderRows() {
    const browsing = view === "papers";
    const collection = browsing ? papers || [] : sources;
    const q = norm(search.value).split(/\s+/);
    const filtered = collection.filter((s) => {
      const haystack = norm(
        [
          s.title,
          s.reference,
          s.level,
          s.subject,
          s.series,
          s.kind,
          s.year,
        ].join(" "),
      );
      return (
        (!level.value || level.value === s.level) &&
        (!subject.value || subject.value === s.subject) &&
        (!track.value ||
          s.series === "Toutes" ||
          s.series.split(", ").includes(track.value)) &&
        (browsing
          ? !year.value || year.value === String(s.year)
          : !kind.value || kind.value === s.kind) &&
        q.every((word) => haystack.includes(word))
      );
    });
    total.textContent =
      filtered.length +
      " résultat" +
      (filtered.length === 1 ? "" : "s") +
      " sur " +
      collection.length;
    rows.replaceChildren();
    if (!filtered.length)
      rows.append(
        el("p", "bank-empty", "Aucun résultat. Essayez une autre recherche."),
      );
    const first = sources.find((s) => selected.has(s.id));
    for (const s of filtered.slice(0, limit)) {
      const item = el("article", "bank-item");
      const name = el("strong", "", s.title);
      const info = el(
        "div",
        "bank-meta",
        el(
          "span",
          "pill",
          browsing
            ? [s.kind, s.year].filter(Boolean).join(" · ")
            : s.id.startsWith("solution:")
              ? s.limit
                ? "Solution à compléter"
                : "Solution MISSION"
              : s.kind,
        ),
        el(
          "small",
          "",
          [s.level, s.series, s.subject].filter(Boolean).join(" · "),
        ),
      );
      const details = el("div", "bank-info", info);
      const actions = el("div", "bank-actions");
      if (browsing) {
        details.append(name);
        actions.append(
          link(s.reference),
          button("Préremplir", "", () => prefill(s)),
        );
      } else {
        const box = input("pick-" + rows.children.length, "checkbox");
        box.checked = selected.has(s.id);
        box.disabled = Boolean(
          first && (first.level !== s.level || first.subject !== s.subject),
        );
        if (box.disabled)
          name.title =
            "Videz la sélection pour changer d’examen ou de discipline.";
        if (box.checked) item.classList.add("is-picked");
        box.onchange = () => {
          if (box.checked && selected.size >= 10) {
            box.checked = false;
            toast("Sélection limitée à dix ressources.");
            return;
          }
          if (box.checked) selected.add(s.id);
          else selected.delete(s.id);
          renderRows();
          document.getElementById(box.id)?.focus({ preventScroll: true });
        };
        details.append(el("label", "bank-check", box, name));
        const read = button("Lire", "", () => {
          if (item.querySelector(".bank-reading")) {
            item.querySelector(".bank-reading").remove();
            read.textContent = "Lire";
            return;
          }
          run(async () => {
            const { source } = await request({ action: "read", id: s.id });
            const reading = el("div", "bank-reading", link(source.reference));
            if (source.id.startsWith("solution:")) {
              if (/^bac-[0-9]+[.]png$/.test(source.figure)) {
                const image = el("img", "bank-figure");
                image.alt = "Graphique de correction " + source.title;
                image.src = "/figures/" + source.figure;
                const zoom = el("a", "", image);
                zoom.href = image.src;
                zoom.target = "_blank";
                zoom.rel = "noopener noreferrer";
                reading.append(zoom);
              }
              const [intro, ...sections] = source.text.split(/^## /m);
              reading.append(el("p", "bank-intro", intro));
              for (const section of sections) {
                const [heading, ...lines] = section.trim().split("\n");
                const details = el(
                  "details",
                  "bank-section",
                  el("summary", "", heading),
                  el("p", "", lines.join("\n")),
                );
                reading.append(details);
              }
            } else reading.append(el("pre", "", source.text));
            item.append(reading);
            read.textContent = "Fermer";
          });
        });
        actions.append(read);
        if (s.id.startsWith("doc:"))
          actions.append(
            button(
              "Supprimer",
              "",
              () => {
                if (
                  !confirm(
                    "Supprimer définitivement « " +
                      s.title +
                      " » de la banque ?",
                  )
                )
                  return;
                run(async () => {
                  await request({ action: "delete", id: s.id });
                  sources = sources.filter((entry) => entry.id !== s.id);
                  selected.delete(s.id);
                  renderRows();
                  toast("Document supprimé.");
                });
              },
              "bank-danger",
            ),
          );
      }
      item.append(details, actions);
      rows.append(item);
    }
    if (filtered.length > limit)
      rows.append(
        button("Afficher plus", "bank-more", () => {
          limit += 12;
          renderRows();
        }),
      );
    if (!browsing) selection();
  }

  const title = input("title");
  const exam = select("exam", levels);
  const discipline = select("discipline", subjects);
  const type = select("type", kinds);
  const classroom = input("class", "text", "Ex. A2");
  const suggestions = el("datalist", "");
  suggestions.id = "bank-suggestions";
  classroom.setAttribute("list", suggestions.id);
  for (const value of series) suggestions.append(new Option(value, value));
  const reference = input(
    "reference",
    "text",
    "Auteur, ouvrage, page ou lien HTTPS",
  );
  const file = input("file", "file");
  file.accept = ".pdf,.docx,.doc";
  const text = el("textarea", "");
  Object.assign(text, {
    id: "bank-text",
    rows: 10,
    placeholder: "Collez un texte ou relisez le contenu extrait du fichier.",
  });
  const rights = input("rights", "checkbox");
  for (const control of [title, classroom, reference, text, rights])
    control.required = true;
  exam.onchange = () => {
    classroom.readOnly = exam.value === "BEPC";
    classroom.value = classroom.readOnly ? "3e" : "Toutes";
  };
  exam.onchange();
  title.maxLength = 180;
  reference.maxLength = 500;
  classroom.maxLength = 32;
  text.maxLength = 200000;
  discipline.required = true;
  const form = el("form", "bank-form");
  const fileLabel = field("Fichier PDF, DOCX ou DOC · 8 Mio maximum", file);
  const extract = button("Extraire le texte", "bank-extract", () => {
    const doc = file.files[0];
    if (
      !doc ||
      !doc.size ||
      doc.size > 8 * 1024 * 1024 ||
      !/[.](pdf|docx?)$/i.test(doc.name)
    ) {
      toast("Choisissez un PDF, DOCX ou DOC non vide de 8 Mio maximum.");
      return;
    }
    if (!rights.reportValidity()) return;
    if (
      text.value.trim() &&
      !confirm("Remplacer le texte actuel par l’extraction ?")
    )
      return;
    run(async () => {
      const result = await request({
        action: "extract",
        filename: doc.name,
        data: await encode(doc),
      });
      if (!result.text?.trim())
        throw Error("Aucun texte extrait. Collez une transcription.");
      text.value = result.text;
      if (!title.value.trim()) title.value = doc.name.replace(/[.][^.]+$/, "");
      toast("Extraction terminée. Relisez le texte avant l’enregistrement.");
    }, "Extraction du texte…");
  });

  let paperReference = null;
  const extractPaper = button(
    "Extraire depuis la source",
    "bank-extract-paper",
    () => {
      if (
        !paperReference ||
        reference.value !== paperReference ||
        !rights.reportValidity()
      )
        return;
      if (
        text.value.trim() &&
        !confirm("Remplacer le texte actuel par l’extraction ?")
      )
        return;
      run(async () => {
        try {
          const result = await request({
            action: "extractPaper",
            reference: paperReference,
          });
          if (!result.text?.trim()) throw Error("Aucun texte extrait.");
          text.value = result.text;
          toast(
            "Vérifiez les pages et retirez les passages inutiles avant l’enregistrement.",
          );
        } catch (error) {
          throw Error(
            (error.message || "Extraction impossible.") +
              " Téléversez le fichier ou collez le texte.",
          );
        }
      }, "Extraction depuis la référence…");
    },
  );
  extractPaper.hidden = true;
  reference.oninput = () => {
    extractPaper.hidden = !paperReference || reference.value !== paperReference;
  };
  const save = button("Enregistrer la ressource", "bank-save", null, "primary");
  save.type = "submit";
  form.append(
    el("h2", "", "Importer une ressource"),
    el(
      "p",
      "muted",
      "Le texte peut aussi être collé directement. Vérifiez les formules et les tableaux après extraction.",
    ),
    el(
      "label",
      "bank-check bank-rights",
      rights,
      "Je dispose des droits nécessaires et le contenu ne comporte aucune donnée personnelle.",
    ),
    el("div", "bank-upload", fileLabel, extract),
    field("Titre", title),
    el(
      "div",
      "bank-fields",
      field("Examen", exam),
      field("Série", classroom),
      field("Discipline", discipline),
      field("Type", type),
    ),
    suggestions,
    field("Source ou référence", reference),
    extractPaper,
    field("Texte pédagogique", text),
    el(
      "small",
      "bank-note",
      "Pour une correction précise, écrivez une ligne par notion au format question | réponse | explication. Exemple — Quel organe pompe le sang ? | cœur | Le cœur propulse le sang dans les vaisseaux.",
    ),
    save,
  );
  function prefill(s) {
    if (
      (text.value || title.value || file.files.length || reference.value) &&
      !confirm("Remplacer la saisie en cours ?")
    )
      return;
    form.reset();
    title.value = s.title;
    exam.value = s.level;
    exam.onchange();
    if (exam.value === "BAC") classroom.value = s.series || "Toutes";
    discipline.value = s.subject;
    type.value = s.kind === "Corrigé" ? "Corrigé" : "Sujet";
    paperReference = reference.value = s.reference;
    extractPaper.hidden = false;
    switchTo("import");
    toast("Référence copiée. Confirmez les droits avant toute extraction.");
  }
  form.onsubmit = (e) => {
    e.preventDefault();
    if (!form.reportValidity()) return;
    if (text.value.length > 200000) {
      toast("Réduisez le texte à 200 000 caractères maximum.");
      return;
    }
    run(async () => {
      const { id } = await request({
        action: "save",
        title: title.value.trim(),
        level: exam.value,
        series: classroom.value.trim(),
        subject: discipline.value,
        kind: type.value,
        reference: reference.value.trim(),
        text: text.value.trim(),
        rights: rights.checked,
      });
      form.reset();
      paperReference = null;
      extractPaper.hidden = true;
      exam.onchange();
      loaded = false;
      for (const ctl of [search, level, subject, track, kind, year])
        ctl.value = "";
      selected.clear();
      selected.add(id);
      toast("Document enregistré et sélectionné.");
      await show("sources");
    }, "Enregistrement…");
  };
  async function show(key) {
    view = key;
    limit = 12;
    tabs.forEach((b) =>
      b.setAttribute("aria-pressed", String(b.id === "bank-" + view)),
    );
    if (key === "import") {
      body.replaceChildren(form);
      return;
    }
    const browsing = key === "papers";
    body.replaceChildren(
      button("Réessayer", "bank-retry", () => switchTo(key)),
    );
    if (browsing && !papers)
      papers = (await request({ action: "papers" })).papers;
    if (!browsing && !loaded) {
      sources = (await request({ action: "list" })).sources;
      loaded = true;
      sources.sort(
        (a, b) =>
          Number(b.id.startsWith("doc:")) - Number(a.id.startsWith("doc:")),
      );
    }
    const allSeries = new Set([
      "3e",
      ...series,
      ...(browsing ? papers : sources).map((s) => s.series).filter(Boolean),
    ]);
    const previous = track.value;
    options(track, [...allSeries], "Toutes les séries");
    if (allSeries.has(previous)) track.value = previous;
    if (browsing)
      options(
        year,
        [...new Set(papers.map((s) => String(s.year)).filter(Boolean))]
          .sort()
          .reverse(),
        "Toutes les années",
      );
    filters.replaceChildren(
      field("Recherche", search),
      field("Examen", level),
      field("Discipline", subject),
      field("Série", track),
      browsing ? field("Année", year) : field("Type", kind),
    );
    if (browsing)
      body.replaceChildren(
        el(
          "p",
          "muted",
          "Ouvrez une référence pour consulter la source. Le préremplissage copie les informations bibliographiques. Importez ensuite le document autorisé.",
        ),
        results,
      );
    else
      body.replaceChildren(
        el("div", "bank-layout", results, el("aside", "", panel)),
      );
    renderRows();
  }
  function switchTo(key) {
    return run(() => show(key));
  }
  return switchTo("sources");
}
