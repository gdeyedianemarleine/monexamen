import { inspectZip, unpack, classify } from "./archive.js";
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
  "F3",
  "F4",
  "G1",
  "G2",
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
      const page = /^#page=([0-9]+)$/.exec(u.hash);
      return el("small", "", "Document du catalogue" +
        (page ? " · p. " + page[1] : ""));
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
    ["zip", "Archives ZIP", "bank-zip"],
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
    if (
      chosen.some(
        (s) =>
          s.pair &&
          chosen.some(
            (other) =>
              other.id !== s.id &&
              other.pair === s.pair &&
              other.batch === s.batch,
          ),
      )
    )
      panel.append(
        el(
          "p",
          "muted",
          "Pour chaque duo, le générateur travaille sur le corrigé et cite les deux documents. Le duo compte pour un seul support.",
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
          s.path,
          s.archive,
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
          s.series.split(/[,/ -]+/).includes(track.value)) &&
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
      if (s.archive) {
        details.append(el("small", "", s.archive + " / " + s.path));
        const paired =
          s.pair &&
          sources.find(
            (other) =>
              other.id !== s.id &&
              other.pair === s.pair &&
              other.batch === s.batch,
          );
        if (paired)
          actions.append(
            button("Sélectionner le duo", "", () => {
              selected.clear();
              selected.add(s.id);
              selected.add(paired.id);
              renderRows();
            }),
          );
      }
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

  const archivePanel = el("section", "bank-form");
  const archiveFile = input("zip-file", "file");
  archiveFile.accept = ".zip";
  const zipList = el("div", "zip-list");
  const zipPreview = el("div", "zip-preview");
  const zipSummary = el("p", "muted");
  const zipSearch = input(
    "zip-search",
    "search",
    "Année, dossier ou discipline",
  );
  const zipRights = input("zip-rights", "checkbox");
  const zipReviewed = input("zip-reviewed", "checkbox");
  const zipReady = button(
    "Préparer le lot",
    "bank-zip-prepare",
    prepareZip,
    "primary",
  );
  const zipSave = button(
    "Enregistrer le lot",
    "bank-zip-save",
    saveZip,
    "primary",
  );
  const zipNext = button(
    "Sélectionner les 10 premiers",
    "bank-zip-next",
    () => {
      for (const entry of visibleZip()) {
        if (picks.size === 10) break;
        if (!entry.error && !entry.saved) picks.add(entry);
      }
      renderZip();
    },
  );
  const zipClear = button("Vider la sélection", "bank-zip-clear", () => {
    picks.clear();
    renderZip();
  });
  const zipEdit = button("Modifier la sélection", "bank-zip-edit", () => {
    if (confirm("Abandonner la relecture du lot en cours ?")) resetPreview();
  });
  const zipControls = el(
    "div",
    "",
    field("Filtrer les documents", zipSearch),
    row(zipNext, zipClear),
    zipSummary,
    zipList,
    el(
      "label",
      "bank-check bank-rights",
      zipRights,
      "Je confirme mes droits sur les documents sélectionnés et l’absence de données personnelles, y compris dans les noms et chemins.",
    ),
    zipReady,
  );
  const zipCheck = el(
    "div",
    "",
    el(
      "label",
      "bank-check bank-rights",
      zipReviewed,
      "J’ai vérifié les extraits, les attributions, les références et chaque lien sujet-corrigé.",
    ),
    row(zipSave, zipEdit),
  );
  const picks = new Set();
  let files = [],
    limitZip = 20,
    localZip,
    forms = [];
  archivePanel.append(
    el("h2", "", "Importer une archive ZIP"),
    el(
      "p",
      "muted",
      "PDF, Word, PNG, JPEG et WebP • 8 Mio par document. Le ZIP reste dans le navigateur. Seuls les fichiers choisis passent au studio local, un à la fois.",
    ),
    el(
      "div",
      "bank-upload",
      field("ZIP classique • 2 Gio et 5 000 entrées au maximum", archiveFile),
    ),
    zipControls,
    zipPreview,
    zipCheck,
  );
  zipCheck.hidden = zipControls.hidden = true;
  archiveFile.onchange = () =>
    run(async () => {
      zipControls.hidden = zipCheck.hidden = true;
      zipPreview.replaceChildren();
      files = [];
      picks.clear();
      forms = [];
      localZip = archiveFile.files[0];
      if (!localZip) return;
      files = await inspectZip(localZip);
      for (const f of files)
        if (!f.error) Object.assign(f, classify(f.path, subjects));
      zipSearch.value = "";
      limitZip = 20;
      resetPreview();
    }, "Lecture locale du répertoire ZIP…");
  function resetPreview() {
    forms = [];
    zipPreview.replaceChildren();
    zipCheck.hidden = true;
    zipControls.hidden = false;
    archiveFile.disabled = false;
    renderZip();
  }
  function visibleZip() {
    const q = norm(zipSearch.value);
    return files.filter((f) =>
      norm([f.path, f.kind, f.subject, f.level, f.series].join(" ")).includes(
        q,
      ),
    );
  }
  zipSearch.oninput = () => {
    limitZip = 20;
    renderZip();
  };
  function renderZip() {
    const matches = visibleZip();
    zipList.replaceChildren();
    zipRights.checked = false;
    zipReady.disabled = !picks.size;
    zipSummary.textContent =
      matches.length +
      " / " +
      files.length +
      " fichiers · " +
      files.filter((f) => f.error).length +
      " écartés · " +
      files.filter((f) => f.saved).length +
      " enregistrés · " +
      picks.size +
      " / 10 sélectionnés";
    for (const f of matches.slice(0, limitZip)) {
      const ctl = input("zip-pick-" + zipList.childElementCount, "checkbox");
      ctl.checked = picks.has(f);
      ctl.disabled = !!(f.error || f.saved);
      ctl.onchange = () => {
        if (ctl.checked && picks.size >= 10) {
          ctl.checked = false;
          toast("Limitez le lot à 10 documents.");
          return;
        }
        if (ctl.checked) picks.add(f);
        else picks.delete(f);
        renderZip();
      };
      zipList.append(
        el(
          "label",
          "bank-check",
          ctl,
          el(
            "span",
            "",
            el("strong", "", f.path),
            el(
              "small",
              "",
              f.error ||
                (f.saved
                  ? "Enregistré"
                  : [
                      f.kind,
                      f.subject,
                      f.level,
                      f.series,
                      Math.ceil(f.size / 1024) + " Kio",
                    ]
                      .filter(Boolean)
                      .join(" · ")),
            ),
          ),
        ),
      );
    }
    if (matches.length > limitZip)
      zipList.append(
        button("Afficher plus", "", () => {
          limitZip += 20;
          renderZip();
        }),
      );
  }
  function previewItem(file, result) {
    const i = forms.length;
    const controls = {};
    const add = (key, control, value) => {
      controls[key] = control;
      control.value = value;
      control.required = key !== "pair";
      control.oninput = () => {
        zipReviewed.checked = false;
      };
      return control;
    };
    const type = add(
      "kind",
      select("zip-type-" + i, kinds),
      file.kind,
    );
    const name = add("title", input("zip-title-" + i), file.title);
    const exam = add(
      "level",
      select("zip-level-" + i, levels, "Choisir"),
      file.level,
    );
    const discipline = add(
      "subject",
      select("zip-subject-" + i, subjects, "Choisir"),
      file.subject,
    );
    const track = add(
      "series",
      select("zip-track-" + i, ["3e", ...series], "Choisir"),
      file.series,
    );
    exam.onchange = () => {
      track.value = exam.value === "BEPC" ? "3e" : "";
    };
    const reference = add("reference", input("zip-reference-" + i), file.path);
    const pair = add("pair", input("zip-pair-" + i, "text", "Facultatif"), "");
    const content = add("text", el("textarea"), result.text);
    content.rows = 7;
    content.maxLength = 200000;
    name.maxLength = 180;
    pair.maxLength = 80;
    reference.maxLength = 500;
    const item = { file, controls, sha256: result.sha256 };
    forms.push(item);
    const card = el(
      "article",
      "bank-panel zip-doc",
      el("h3", "", file.path),
      field("Titre", name),
      el(
        "div",
        "bank-fields",
        field("Type", type),
        field("Discipline", discipline),
        field("Examen", exam),
        field("Série", track),
      ),
      field("Référence de la source", reference),
      field("Lien sujet-corrigé", pair),
      field("Extrait à vérifier", content),
      button("Écarter cette fiche", "", () => {
        forms = forms.filter((f) => f !== item);
        if (pair.value.trim()) {
          for (const other of forms)
            if (other.controls.pair.value.trim() === pair.value.trim())
              other.controls.pair.value = "";
        }
        card.remove();
        zipReviewed.checked = false;
        zipSave.disabled = !forms.length;
        zipPreview.querySelector("strong").textContent =
          forms.length + " sur " + picks.size + " documents à relire";
      }),
    );
    zipPreview.append(card);
  }
  function prepareZip() {
    if (!zipRights.checked) {
      toast("Confirmez les droits et la confidentialité.");
      return;
    }
    run(async () => {
      forms = [];
      zipPreview.replaceChildren(
        el("h2", "", "Relire le lot"),
        el(
          "p",
          "muted",
          "Vérifiez les catégories proposées. Pour associer un sujet avec son corrigé, inscrivez le même identifiant de lien sur leurs deux fiches. Laissez vide pour un document indépendant.",
        ),
        el(
          "p",
          "bank-note",
          "Pour générer des questions précises, ajoutez au corrigé des lignes question | réponse | explication. Les extraits sont conservés, les fichiers originaux ne le sont pas.",
        ),
      );
      let i = 0;
      for (const file of picks) {
        if (!root.contains(app)) return;
        status.textContent =
          "Extraction locale " + ++i + " / " + picks.size + " · " + file.path;
        try {
          const blob = await unpack(localZip, file);
          const result = await request({
            action: "extract",
            filename: "document." + file.path.split(".").pop(),
            data: await encode(blob),
          });
          previewItem(file, result);
        } catch (error) {
          zipPreview.append(
            el(
              "p",
              "bank-status",
              file.path + " · Exclu du lot. " + error.message,
            ),
          );
        }
      }
      for (const form of forms) {
        const key = form.file.pairKey;
        const matching = forms.filter(
          (x) =>
            x.file.pairKey === key &&
            x.file.subject === form.file.subject &&
            x.file.level === form.file.level &&
            x.file.series === form.file.series,
        );
        if (
          key &&
          key.length <= 80 &&
          form.file.level &&
          form.file.subject &&
          form.file.series &&
          matching.length === 2 &&
          matching.some((m) => m.file.kind === "Sujet") &&
          matching.some((m) => m.file.kind === "Corrigé")
        ) {
          form.controls.pair.value = "Lien " + (forms.indexOf(matching[0]) + 1);
        }
      }
      zipCheck.hidden = false;
      zipControls.hidden = true;
      zipSave.disabled = !forms.length;
      zipReviewed.checked = false;
      archiveFile.disabled = true;
      zipPreview.prepend(
        el(
          "strong",
          "",
          forms.length + " sur " + picks.size + " documents à relire",
        ),
      );
    });
  }
  function saveZip() {
    if (!zipReviewed.checked) {
      toast("Confirmez la relecture de ce lot.");
      return;
    }
    const items = [];
    for (const { file, sha256, controls } of forms) {
      const item = { path: file.path, sha256 };
      for (const [key, ctl] of Object.entries(controls)) {
        if (!ctl.reportValidity()) return;
        item[key] = ctl.value.trim();
      }
      items.push(item);
    }
    run(async () => {
      const { ids } = await request({
        action: "saveArchive",
        archive: localZip.name,
        items,
        rights: zipRights.checked,
        reviewed: zipReviewed.checked,
      });
      for (const form of forms) form.file.saved = true;
      picks.clear();
      resetPreview();
      selected.clear();
      for (const [i, item] of items.entries())
        if (
          item.level === items[0].level &&
          item.subject === items[0].subject &&
          item.series === items[0].series
        )
          selected.add(ids[i]);
      count.value =
        selected.size -
        new Set(
          items
            .filter((item, i) => selected.has(ids[i]) && item.pair)
            .map((item) => item.pair),
        ).size;
      for (const ctl of [search, level, subject, track, kind, year])
        ctl.value = "";
      loaded = false;
      toast(
        ids.length +
          " ressources enregistrées. Premier parcours sélectionné. Revenez à Archives ZIP pour continuer.",
      );
      await show("sources");
    }, "Enregistrement du lot relu…");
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
  file.accept = ".pdf,.docx,.doc,.jpg,.jpeg,.png,.webp";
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
  const fileLabel = field(
    "Fichier PDF, Word, JPEG, PNG ou WebP · 8 Mio maximum",
    file,
  );
  const extract = button("Extraire le texte", "bank-extract", () => {
    const doc = file.files[0];
    if (
      !doc ||
      !doc.size ||
      doc.size > 8 * 1024 * 1024 ||
      !/[.](pdf|docx?|jpe?g|png|webp)$/i.test(doc.name)
    ) {
      toast(
        "Choisissez un PDF, Word, JPEG, PNG ou WebP non vide de 8 Mio maximum.",
      );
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
    if (key === "zip") {
      body.replaceChildren(archivePanel);
      return;
    }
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
