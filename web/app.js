import { acceptsAnswer } from "./answers.js";
import { mountBank } from "./bank.js";
import { mountLab } from "./lab.js";
const experiments = {
  ohm: "Loi d’Ohm",
  projectile: "Trajectoire et énergie",
  derivative: "Dérivée et tangente",
  lens: "Lentilles et foyer",
  foodweb: "Réseaux alimentaires",
};
const models = (current) =>
  Object.entries(experiments)
    .map(
      ([k, v]) =>
        `<option value="${k}" ${current === k ? "selected" : ""}>${v}</option>`,
    )
    .join("");
const $ = (s) => document.querySelector(s);
const root = $("#root");
const esc = (v) =>
  String(v)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll('"', "&quot;");
const { subjects, technicalSubjects, types } = await (
  await fetch("/catalog.json")
).json();
subjects.push(...technicalSubjects);
const example = await (await fetch("/example.json")).json();
const btn = (id, text, cls = "") =>
  `<button id="${id}" class="${cls}">${text}</button>`;
const opts = (list, current) =>
  list
    .map((v) => `<option ${v === current ? "selected" : ""}>${esc(v)}</option>`)
    .join("");
const stateNames = {
  draft: "Brouillon",
  pending: "En relecture",
  published: "Publié",
};
let token = "",
  role = null,
  lessons = [],
  current = { content: example },
  open = 0,
  step = 0,
  answers = Object.create(null),
  mode = "editor",
  timer,
  dirty = false;
const doc = () => current.content;
const on = (id, fn) => {
  const el = $("#" + id);
  if (el) el.onclick = fn;
};
function toast(msg) {
  $("#toast").textContent = msg;
  clearTimeout(timer);
  timer = setTimeout(() => ($("#toast").textContent = ""), 4500);
}
async function api(payload, path = "/api/lessons") {
  const res = await fetch(path, {
    method: payload ? "POST" : "GET",
    headers: {
      ...(token ? { Authorization: "Bearer " + token } : {}),
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  const result = await res.json();
  if (!res.ok) throw Error(result);
  return result;
}
async function refresh() {
  const session = token;
  const data = await api();
  if (session !== token) return;
  role = data.role;
  $("#bank").hidden = role !== "superadmin";
  $("#support").hidden = role !== "reviewer";
  lessons = data.lessons;
  $("#login").textContent = role
    ? { author: "Auteur", reviewer: "Relecteur", superadmin: "Super admin" }[
        role
      ] + " · Déconnexion"
    : "Connexion";
}
function leave() {
  return !dirty || confirm("Abandonner les modifications non enregistrées ?");
}
window.onbeforeunload = (e) => {
  if (dirty) e.preventDefault();
};
on("login", () => {
  if (root.inert) return;
  if (token) {
    if (leave()) {
      token = "";
      role = null;
      $("#bank").hidden = true;
      $("#support").hidden = true;
      root.replaceChildren();
      dirty = false;
      current = { content: example };
      library();
    }
  } else {
    $("dialog").returnValue = "";
    $("#key").type = "password";
    $("#reveal-key").checked = false;
    $("dialog").showModal();
  }
});
$("#reveal-key").onchange = () => {
  $("#key").type = $("#reveal-key").checked ? "text" : "password";
};
$("dialog").onclose = async () => {
  if ($("dialog").returnValue !== "ok") {
    $("#key").value = "";
    return;
  }
  token = $("#key").value.trim();
  $("#key").value = "";
  try {
    if (!token) throw Error("Clé requise.");
    await refresh();
    if (role === "superadmin" && !dirty) $("#bank").click();
    else if (role === "author" && mode === "editor") editor();
    else if (!root.inert && leave()) {
      dirty = false;
      library();
    }
  } catch (e) {
    token = "";
    toast(e.message);
  }
};
on("library", () => {
  if (!root.inert && leave()) {
    dirty = false;
    library();
  }
});
on("studio", () => {
  if (!root.inert && mode !== "editor" && leave()) edit({ content: example });
});
on("bank", async () => {
  if (role !== "superadmin" || root.inert || !leave()) return;
  dirty = false;
  mode = "bank";
  tabs(false);
  const pane = document.createElement("div");
  root.replaceChildren(pane);
  const session = token;
  try {
    await mountBank(pane, {
      subjects,
      toast,
      request: async (body) => {
        if (!pane.isConnected || session !== token)
          throw Error("Session terminée.");
        return api(body, "/api/sources");
      },
      openDraft(content) {
        if (pane.isConnected && session === token) {
          edit({ content });
          dirty = true;
          toast("Brouillon généré. Vérifiez les réponses avant la soumission.");
        }
      },
    });
  } catch (e) {
    toast(e.message);
  }
});
on("support", async () => {
  if (role !== "reviewer" || root.inert || !leave()) return;
  dirty = false;
  mode = "support";
  tabs(false);
  const session = token;
  const pane = document.createElement("div");
  root.replaceChildren(pane);
  pane.textContent = "Ouverture de l’assistance…";
  const active = () => pane.isConnected && session === token;
  try {
    const { mountSupport } = await import("./support.js");
    if (!active()) return;
    mountSupport(pane, {
      request: async (body) => {
        if (!active()) throw Error("Session terminée.");
        const result = await api(body, "/api/support");
        if (!active()) throw Error("Session terminée.");
        return result;
      },
      setDirty(value) {
        if (active()) dirty = value;
      },
      leave,
    });
  } catch {
    if (active()) pane.textContent = "Assistance indisponible. Réouvrez cet onglet.";
  }
});
function tabs(studio) {
  $("#support").className = mode === "support" ? "active" : "";
  $("#bank").className = mode === "bank" ? "active" : "";
  $("#samples").className = mode === "samples" ? "active" : "";
  $("#lab").className = mode === "lab" ? "active" : "";
  if (["samples", "lab", "bank", "support"].includes(mode)) {
    $("#studio").className = $("#library").className = "";
    return;
  }
  $("#studio").className = studio ? "active" : "";
  $("#library").className = studio ? "" : "active";
}
function reset() {
  step = 0;
  answers = Object.create(null);
}
function edit(row) {
  current = structuredClone(row);
  open = 0;
  dirty = false;
  reset();
  editor();
}
function fresh(type) {
  const data = { text: "" },
    settings = {};
  if (["choice", "boolean", "gap"].includes(type)) {
    data.feedback = "";
    settings.points = 1;
    if (type !== "gap") {
      data.options = type === "boolean" ? ["Vrai", "Faux"] : ["", ""];
      data.answer = 0;
    }
  }
  if (["gap", "card"].includes(type)) data.answer = "";
  if (type === "scale") settings.factor = 2;
  if (type === "lab") settings.model = "ohm";
  return { id: crypto.randomUUID(), schema: 1, type, data, settings, alt: "" };
}
function field(label, key, v, area = false, number = false) {
  return `<label>${label}${area ? `<textarea data-field="${key}">${esc(v)}</textarea>` : `<input data-field="${key}" type="${number ? "number" : "text"}" value="${esc(v)}">`}</label>`;
}
function blockForm(b) {
  const d = b.data;
  return (
    field("Contenu", "data.text", d.text, true) +
    (d.options
      ? d.options
          .map((v, i) => field("Choix " + (i + 1), "data.options." + i, v))
          .join("") +
        `<label>Bonne réponse<select data-field="data.answer">${d.options.map((_, i) => `<option value="${i}" ${d.answer === i ? "selected" : ""}>Choix ${i + 1}</option>`).join("")}</select></label>` +
        (b.type === "choice"
          ? btn("more", "+ Choix") + btn("less", "− Choix")
          : "")
      : "answer" in d
        ? field("Réponse", "data.answer", d.answer)
        : "") +
    ("feedback" in d
      ? field("Correction détaillée", "data.feedback", d.feedback) +
        field("Points", "settings.points", b.settings.points, false, true)
      : "") +
    (b.type === "lab"
      ? `<label>Simulation<select data-field="settings.model">${models(b.settings.model)}</select></label>`
      : "") +
    (b.type === "scale"
      ? field("Coefficient", "settings.factor", b.settings.factor, false, true)
      : "") +
    field("Alternative accessible (facultatif)", "alt", b.alt)
  );
}
function editor() {
  mode = "editor";
  tabs(true);
  const c = doc(),
    blocks = c.blocks;
  root.innerHTML = `<div class="toolbar"><div><small>ESPACE ENSEIGNANT</small><h1>Studio pédagogique</h1></div><div class="row">${btn("new", "+ Nouveau")}${btn("save", "Enregistrer")}${btn("submit", "Soumettre →", "primary")}</div></div>
 <div class="grid"><div><section><div class="row"><h2>Fiche de la leçon</h2><span class="pill">${current.id ? "V" + current.version + " · " + stateNames[current.state] : "Non enregistré"}</span></div>
 ${current.note ? "<p>" + esc(current.note) + "</p>" : ""}
 ${field("Titre", "title", c.title)}<div class="pair"><label>Discipline<select data-field="subject">${opts(subjects, c.subject)}</select></label><label>Examen<select data-field="level">${opts(["BEPC", "BAC"], c.level)}</select></label></div>
 ${field("Compétence", "skill", c.skill)}${field("Source", "source", c.source)}
 <div class="row">${btn("import", "Importer JSON", "mini")}${btn("export", "Exporter JSON ↓", "mini")}</div></section>
 <section><div class="row"><h2>Blocs pédagogiques <span class="pill">${blocks.length}</span></h2></div>
 ${blocks.map((b, i) => `<div draggable="true" class="block ${open === i ? "open" : ""}" data-i="${i}"><div class="row"><button class="mini name" data-act="toggle">⠿　${i + 1}. ${types[b.type]}</button>${["up", "down", "remove"].map((act, j) => `<button class="mini" data-act="${act}" aria-label="${["Monter", "Descendre", "Supprimer"][j]} le bloc ${i + 1}">${["↑", "↓", "×"][j]}</button>`).join("")}</div>${open === i ? blockForm(b) : ""}</div>`).join("")}
 <div class="pair"><select aria-label="Type de bloc" id="kind">${Object.entries(
   types,
 )
   .map(([k, v]) => `<option value="${k}">${v}</option>`)
   .join(
     "",
   )}</select>${btn("add", "+ Ajouter", "primary")}</div></section></div><aside><article class="preview" id="preview"></article></aside></div>`;
  render();
  function update(i) {
    dirty = true;
    open = i;
    reset();
    step = Math.max(0, i);
    editor();
  }
  function move(i, j) {
    if (j < 0 || j >= blocks.length) return;
    blocks.splice(j, 0, blocks.splice(i, 1)[0]);
    update(j);
  }
  let drag;
  document.querySelectorAll(".block").forEach((el) => {
    const i = +el.dataset.i;
    el.ondragstart = () => (drag = i);
    el.ondragover = (e) => e.preventDefault();
    el.ondrop = (e) => {
      e.preventDefault();
      if (Number.isInteger(drag)) move(drag, i);
    };
    el.querySelectorAll("[data-act]").forEach(
      (button) =>
        (button.onclick = () => {
          const act = button.dataset.act;
          if (act === "toggle") {
            open = open === i ? -1 : i;
            step = i;
            editor();
          } else if (act === "remove") {
            if (confirm("Supprimer ce bloc ?")) {
              blocks.splice(i, 1);
              update(0);
            }
          } else {
            move(i, i + (act === "up" ? -1 : 1));
            $(".open [data-act=" + act + "]")?.focus();
          }
        }),
    );
  });
  document.querySelectorAll("[data-field]").forEach(
    (el) =>
      (el.oninput = () => {
        const keys = el.dataset.field.split("."),
          last = keys.pop();
        const obj = keys.reduce(
          (o, k) => o[k],
          el.closest(".block") ? blocks[open] : c,
        );
        obj[last] = typeof obj[last] === "number" ? Number(el.value) : el.value;
        dirty = true;
        answers = Object.create(null);
        render();
      }),
  );
  on("more", () => {
    const a = blocks[open].data.options;
    if (a.length < 6) {
      a.push("");
      update(open);
    }
  });
  on("less", () => {
    const d = blocks[open].data;
    if (d.options.length > 2) {
      d.options.pop();
      d.answer = Math.min(d.answer, d.options.length - 1);
      update(open);
    }
  });
  on("add", () => {
    blocks.push(fresh($("#kind").value));
    update(blocks.length - 1);
    $(".open textarea").focus();
  });
  on("new", () => {
    if (leave())
      edit({
        content: {
          schema: 1,
          title: "",
          skill: "",
          source: "",
          subject: subjects[0],
          level: "BEPC",
          blocks: ["situation", "objective", "choice"].map(fresh),
        },
      });
  });
  on("export", () => {
    const link = document.createElement("a");
    link.href = URL.createObjectURL(
      new Blob([JSON.stringify(c, null, 2)], { type: "application/json" }),
    );
    link.download = "lecon.json";
    link.click();
    URL.revokeObjectURL(link.href);
  });
  on("import", () => {
    if (leave()) $("#file").click();
  });
  on("save", () => send("save"));
  on("submit", () => send("submit"));
}
$("#file").onchange = async (e) => {
  try {
    const file = e.target.files[0];
    if (file.size > 1000000) throw Error("Fichier trop volumineux.");
    const content = JSON.parse(await file.text());
    const res = await fetch("/api/validate", {
      method: "POST",
      body: JSON.stringify(content),
    });
    if (!res.ok) throw Error(await res.json());
    edit({ content });
    dirty = true;
  } catch (e) {
    toast(e.message);
  } finally {
    e.target.value = "";
  }
};
async function send(action, note = "") {
  if (!role) {
    $("dialog").showModal();
    return;
  }
  if (role === "reviewer" && mode === "editor") {
    toast("Une clé auteur est nécessaire.");
    return;
  }
  const snapshot = JSON.stringify(current);
  root.inert = true;
  try {
    const row = await api({
      action,
      id: current.id || "",
      revision: current.revision || 0,
      content: doc(),
      note,
    });
    if (snapshot !== JSON.stringify(current)) {
      toast("La version précédente est enregistrée. Vérifiez la bibliothèque.");
      return;
    }
    dirty = false;
    if (action === "save") edit(row);
    else await library();
    toast(stateNames[row.state]);
  } catch (e) {
    toast(e.message);
  } finally {
    root.inert = false;
  }
}
async function library() {
  mode = "library";
  tabs(false);
  root.textContent = "Chargement…";
  try {
    await refresh();
  } catch (e) {
    root.textContent = e.message;
    return;
  }
  if (mode !== "library") return;
  root.innerHTML =
    '<h1>Bibliothèque</h1><p class="muted">' +
    (role ? "Historique des versions" : "Leçons publiées") +
    '</p><div class="list"></div>';
  if (!lessons.length) $(".list").textContent = "Aucune leçon disponible.";
  lessons.forEach((row, i) => {
    const latest = lessons.find((r) => r.id === row.id) === row;
    const el = document.createElement("article");
    el.innerHTML = `<span class="pill">${esc(row.content.subject)} · ${row.content.level}</span><h2>${esc(row.content.title) || "Sans titre"}</h2><p>V${row.version} · ${stateNames[row.state] || "Publié"}</p><p>${esc(row.note || "")}</p><footer>${btn("read" + i, "Lire", "primary")}${["author", "superadmin"].includes(role) && latest && row.state !== "pending" ? btn("edit" + i, "Modifier") : ""}</footer>`;
    $(".list").append(el);
    on("edit" + i, () => edit(row));
    on("read" + i, () => read(row));
  });
}
function read(row) {
  current = row;
  mode = "reader";
  reset();
  if (!role)
    step = Math.max(
      0,
      doc().blocks.findIndex((b) => b.id === localStorage.getItem(bookmark())),
    );
  root.innerHTML =
    '<div class="reader">' +
    btn("back", "← Bibliothèque") +
    '<article id="preview"></article><section id="details"></section></div>';
  on("back", row.sample ? samples : library);
  const old = lessons.find(
    (r) => r.id === row.id && r.version === row.version - 1,
  );
  $("#details").innerHTML =
    "<b>Compétence</b><p>" +
    esc(doc().skill) +
    "</p><b>Source</b><p>" +
    esc(doc().source) +
    "</p>" +
    (role && !row.sample
      ? "<details><summary>Comparer les versions JSON</summary><pre>" +
        esc(JSON.stringify(old?.content || {}, null, 2)) +
        "</pre><hr><pre>" +
        esc(JSON.stringify(doc(), null, 2)) +
        "</pre></details>"
      : "") +
    (role === "reviewer" && row.state === "pending"
      ? '<label>Avis<textarea id="note"></textarea></label><footer>' +
        btn("reject", "Renvoyer") +
        btn("publish", "Publier", "primary") +
        "</footer>"
      : "");
  on("reject", () => send("return", $("#note").value));
  on("publish", () => send("publish", $("#note").value));
  render();
}
function bookmark() {
  return "mission:" + current.id + ":" + current.version;
}
function render() {
  const c = doc(),
    n = c.blocks.length,
    b = c.blocks[step],
    box = $("#preview");
  if (!b) {
    box.textContent = "Ajoutez un bloc pour commencer.";
    return;
  }
  if (mode === "reader" && !role) localStorage.setItem(bookmark(), b.id);
  const d = b.data,
    result = answers[b.id],
    quiz = "points" in b.settings;
  const total = c.blocks.reduce((s, x) => s + (x.settings.points || 0), 0);
  const score = Object.values(answers).reduce((s, x) => s + x.points, 0);
  box.innerHTML = `<div class="row"><h2>${mode === "editor" ? "Aperçu élève" : "Lecture"}</h2><span class="pill">${score} / ${total} pts</span></div>
 <div class="hero"><small>${esc(c.subject)} · ${c.level}</small><h2>${esc(c.title)}</h2></div>
 <div class="row"><small>Étape ${step + 1} sur ${n}</small><small>${Math.round(((step + 1) / n) * 100)} %</small></div>
 <progress value="${step + 1}" max="${n}"></progress><div class="slide"><h3>${types[b.type]}</h3>${esc(d.text)}${b.alt ? "<details><summary>Alternative</summary>" + esc(b.alt) + "</details>" : ""}<div id="activity"></div></div>
 <footer>${btn("prev", "← Retour")}${btn("next", step + 1 === n ? "Recommencer ↻" : "Suivant →", "primary")}</footer>`;
  $("#prev").disabled = !step;
  on("prev", () => {
    step--;
    render();
  });
  on("next", () => {
    if (++step === n) reset();
    render();
  });
  const act = $("#activity");
  function answer(value) {
    const good = value === d.answer;
    answers[b.id] = { good, points: good ? b.settings.points : 0 };
    render();
  }
  if (quiz && result) {
    act.innerHTML = `<div class="feedback ${result.good ? "correct" : ""}" role="status"><b>${result.good ? "Bravo !" : "À revoir"}</b><p>Réponse attendue · ${esc(d.options ? d.options[d.answer] : d.answer)}</p>${esc(d.feedback)}</div>`;
  } else if (d.options) {
    d.options.forEach((v, i) => {
      act.insertAdjacentHTML("beforeend", btn("opt" + i, esc(v), "option"));
      on("opt" + i, () => answer(i));
    });
  } else if (b.type === "gap") {
    act.innerHTML =
      '<label>Ta réponse<input id="response"></label>' +
      btn("check", "Vérifier");
    on("check", () =>
      answer(
        acceptsAnswer($("#response").value, d.answer, c.subject)
          ? d.answer
          : null,
      ),
    );
  } else if (b.type === "card") {
    act.innerHTML = btn("flip", "Retourner la carte", "option");
    on("flip", () => (act.textContent = d.answer));
  } else if (b.type === "lab") {
    mountLab(act, b.settings.model);
  } else if (b.type === "scale") {
    act.innerHTML =
      '<label>Quantité<input type="range" min="1" max="10" value="3"></label><output></output>';
    const slider = act.querySelector("input");
    slider.oninput = () =>
      (act.querySelector("output").textContent =
        slider.value +
        " × " +
        b.settings.factor +
        " = " +
        slider.value * b.settings.factor);
    slider.oninput();
  }
}
editor();

let filterSubject = "",
  filterLevel = "";
async function samples() {
  mode = "samples";
  tabs(false);
  root.innerHTML =
    "<h1>Cours modèles</h1><p>Supports originaux à relire avant toute publication. Tu peux les explorer ou en modifier une copie dans le studio.</p>";
  try {
    const docs = await (await fetch("/samples.json")).json();
    if (mode !== "samples") return;
    root.insertAdjacentHTML(
      "beforeend",
      `<div class="pair"><label>Discipline<select id="subject"><option value="">Toutes les disciplines</option>${opts(subjects, filterSubject)}</select></label>
      <label>Examen<select id="exam"><option value="">Tous</option>${opts(["BEPC", "BAC"], filterLevel)}</select></label></div><p id="count"></p><div class="list"></div>`,
    );
    function show() {
      filterSubject = $("#subject").value;
      filterLevel = $("#exam").value;
      const list = $(".list");
      list.replaceChildren();
      docs.forEach((c, i) => {
        if (
          (filterSubject && c.subject !== filterSubject) ||
          (filterLevel && c.level !== filterLevel)
        )
          return;
        const el = document.createElement("article");
        el.innerHTML = `<span class="pill">${esc(c.subject)} · ${esc(c.level)}</span><h2>${esc(c.title)}</h2><p>${esc(c.skill)}</p><footer>${btn("sample" + i, "Étudier", "primary")}${btn("copy" + i, "Copier dans le studio")}</footer>`;
        list.append(el);
        on("sample" + i, () =>
          read({
            id: "sample-" + c.subject + "-" + c.title,
            version: 1,
            content: c,
            sample: true,
          }),
        );
        on("copy" + i, () => {
          edit({ content: c });
          dirty = true;
          window.scrollTo(0, 0);
        });
      });
      $("#count").textContent = list.childElementCount + " leçon(s)";
    }
    $("#subject").onchange = $("#exam").onchange = show;
    show();
  } catch {
    root.textContent = "Les modèles sont indisponibles.";
  }
}
on("samples", () => {
  if (!root.inert && leave()) {
    dirty = false;
    samples();
  }
});
on("lab", () => {
  if (root.inert || !leave()) return;
  dirty = false;
  mode = "lab";
  tabs(false);
  root.innerHTML = `<h1>Laboratoire</h1><section><label>Expérience<select id="experiment">${models("ohm")}</select></label><div id="simulation"></div></section>`;
  const select = $("#experiment");
  select.onchange = () => {
    const el = document.createElement("div");
    $("#simulation").replaceChildren(el);
    mountLab(el, select.value);
  };
  select.onchange();
});
