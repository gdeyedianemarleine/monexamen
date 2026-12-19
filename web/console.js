import { mountSupport } from "./support.js";

const $ = (selector) => document.querySelector(selector);
const root = $("#workspace");
const states = { pending: "En relecture", draft: "Brouillon", published: "Publié" };
let session = null;
let dirty = false;
let view = null;

function node(tag, text, cls = "") {
  const el = document.createElement(tag);
  el.className = cls;
  el.textContent = text;
  return el;
}

function notice(message = "", error = false) {
  $("#notice").className = error ? "error" : "";
  $("#notice").textContent = message;
}

function leave() {
  return !dirty || confirm("Abandonner les modifications non envoyées ?");
}

function disconnect() {
  session?.controller.abort();
  session = view = null;
  dirty = false;
  root.replaceChildren();
  root.hidden = $("nav").hidden = $("#logout").hidden = $("#support").hidden = true;
  $("#role").textContent = "Accès privé";
  $("#key").value = "";
  $("#signin").hidden = false;
  notice();
}

async function request(path, payload) {
  const user = session;
  if (!user) throw Error("Session terminée.");
  const response = await fetch(path, {
    method: payload ? "POST" : "GET",
    headers: {
      Authorization: "Bearer " + user.key,
      ...(payload && { "Content-Type": "application/json" }),
    },
    body: payload && JSON.stringify(payload),
    signal: user.controller.signal,
    cache: "no-store",
    redirect: "error",
  });
  const result = await response.json().catch(() => null);
  if (user !== session) throw Error("Session terminée.");
  if (!response.ok || result === null) {
    throw Error(typeof result === "string" ? result : "Service indisponible. Réessayez.");
  }
  return result;
}

function errorText(e) {
  return e instanceof TypeError ? "Vérifiez la connexion au serveur." : e.message;
}

$("#login").onsubmit = async (event) => {
  event.preventDefault();
  const key = $("#key").value.trim();
  $("#key").value = "";
  if (!key) return notice("Clé requise.", true);
  const user = { key, controller: new AbortController() };
  session = user;
  $("#login button").disabled = true;
  notice("Connexion…");
  try {
    if ($("#space").value === "support") {
      await request("/api/support",{action:"queue"});
      user.role = "support";
      $("#signin").hidden = true;
      $("#role").textContent = "Assistance";
      $("#lessons").hidden = $("#corrections").hidden = true;
      $("nav").hidden = root.hidden = $("#logout").hidden = $("#support").hidden = false;
      $("#support").click();
      return;
    }
    $("#lessons").hidden = $("#corrections").hidden = false;
    const data = await request("/api/lessons");
    if (!["author", "reviewer"].includes(data.role)) throw Error("Accès réservé aux auteurs et relecteurs.");
    user.role = data.role;
    user.rows = data.lessons;
    $("#signin").hidden = true;
    $("#role").textContent = user.role === "author" ? "Auteur" : "Relecteur";
    $("#support").hidden = true;
    $("nav").hidden = root.hidden = $("#logout").hidden = false;
    lessons();
  } catch (e) {
    if (user === session) {
      disconnect();
      notice(errorText(e), true);
    }
  } finally {
    $("#login button").disabled = false;
  }
};

$("#logout").onclick = () => { if (leave()) disconnect(); };
window.addEventListener("pagehide", disconnect);
window.addEventListener("beforeunload", (event) => { if (dirty) event.preventDefault(); });

function start(tab) {
  notice();
  dirty = false;
  for (const btn of $("nav").children) btn.setAttribute("aria-pressed", String(btn.id === tab));
  view = document.createElement("div");
  root.replaceChildren(view);
  return view;
}

$("#support").onclick = () => {
  if (session?.role !== "support" || !leave()) return;
  const pane = start("support");
  mountSupport(pane, {
    request(body) {
      if (view !== pane) throw Error("Session terminée.");
      return request("/api/support", body);
    },
    leave,
    setDirty(value) { if (view === pane) dirty = value; },
  });
};
$("#lessons").onclick = () => { if (session && leave()) lessons(); };

function lessons(selected = null) {
  const pane = start("lessons");
  const user = session;
  const author = user.role === "author";
  const rows = [...user.rows].sort((a, b) => b.version - a.version);
  const seen = new Set();
  const latest = rows.filter(row => {
    if (seen.has(row.id)) return false;
    seen.add(row.id);
    return true;
  });
  if (!author) latest.sort((a, b) => Number(b.state === "pending") - Number(a.state === "pending"));
  pane.innerHTML = `
    <div class="row">
      <h1>${author ? "Cours du studio" : "Relecture des cours"}</h1>
      <button id="refresh">Actualiser</button>
    </div>
    <p class="muted">Après publication, un visa indépendant reste nécessaire pour rendre cette version accessible aux élèves.</p>
    <div class="support-grid">
      <section>
        <div class="row"><h2>Cours</h2><small>${latest.length} au total</small></div>
        ${author ? '<button id="new">+ Importer un cours</button>' : ""}
        <div class="filters">
          <input id="search" type="search" aria-label="Rechercher un cours" placeholder="Titre ou compétence" maxlength="120">
          <select id="subject" aria-label="Discipline"><option value="">Toutes les disciplines</option></select>
          <div>
            <select id="level" aria-label="Examen"><option value="">Examen</option><option>BEPC</option><option>BAC</option></select>
            <select id="state" aria-label="Statut"><option value="">Tous les statuts</option></select>
          </div>
          <div class="row"><small role="status" id="matches"></small><button id="reset">Réinitialiser</button></div>
        </div>
        <div class="support-list"></div>
      </section>
      <article id="detail"></article>
    </div>`;
  const list = $(".support-list");
  const detail = $("#detail");
  const items = new Map();

  async function perform(work) {
    if (pane.inert) return;
    pane.inert = true;
    notice("Traitement en cours…");
    try {
      await work();
    } catch (e) {
      if (pane === view) {
        notice(errorText(e), true);
        $("#notice").scrollIntoView({ block: "nearest" });
      }
    } finally {
      pane.inert = false;
    }
  }

  $("#refresh").onclick = () => {
    if (!leave()) return;
    perform(async () => {
      const data = await request("/api/lessons");
      if (pane !== view) return;
      user.rows = data.lessons;
      lessons();
    });
  };

  function choose(row) {
    if (!leave()) return;
    dirty = false;
    notice();
    for (const [item, button] of items) button.setAttribute("aria-pressed", String(item === row));
    detail.replaceChildren();
    if (row) {
      detail.append(
        node("span", states[row.state], "pill"),
        node("small", "Version " + row.version),
        node("h2", row.content.title),
        node("p", row.content.subject + " · " + row.content.level),
      );
      if (row.state === "published" && row.sha256) {
        const label = node("label", "Empreinte SHA-256 à transmettre au responsable des visas");
        const hash = document.createElement("input");
        hash.readOnly = true;
        hash.value = row.sha256;
        hash.onfocus = () => hash.select();
        label.append(hash);
        const copy = node("button", "Copier l’empreinte");
        copy.onclick = async () => {
          try {
            await navigator.clipboard.writeText(row.sha256);
            copy.textContent = "Empreinte copiée";
          } catch {
            hash.focus();
            hash.select();
            copy.textContent = "Copiez le texte sélectionné";
          }
        };
        detail.append(label, copy, node("p", "Le responsable inscrit cette empreinte dans MISSION_VISAS avec la référence, la date du visa et le niveau d’accès (free ou pass).", "muted"));
      }
      if (row.note) detail.append(node("p", "Avis du relecteur\n" + row.note, "note"));
    } else if (!author) {
      detail.append(node("p", "Aucun cours à relire."));
      return;
    }
    let content = row?.content;
    const preview = node("div", "");
    const actions = node("div", "");
    const previous = rows.find((r) => row && r.id === row.id && r.version === row.version - 1);

    function inspect() {
      preview.replaceChildren();
      if (!content) return;
      preview.append(
        node("h3", content.title),
        node("p", content.skill),
        node("p", "Source · " + content.source, "muted"),
      );
      for (const [i, block] of content.blocks.entries()) {
        preview.append(node("hr", ""), node("strong", (i + 1) + " · " + block.type),
          node("p", block.data.text, "support-text"));
        if (block.data.options) {
          const choices = node("ol", "");
          for (const option of block.data.options) choices.append(node("li", option));
          preview.append(choices);
        }
        if ("answer" in block.data) {
          const answer = block.data.options?.[block.data.answer] ?? block.data.answer;
          preview.append(node("p", "Réponse · " + answer, "note"));
        }
        if (block.data.feedback) preview.append(node("p", block.data.feedback));
        if (block.alt) preview.append(node("p", "Alternative · " + block.alt));
      }
      for (const [label, doc] of [["Données du cours", content], ["Version précédente", previous?.content]]) {
        if (!doc) continue;
        const info = node("details", "");
        info.append(node("summary", label), node("pre", JSON.stringify(doc, null, 2)));
        preview.append(info);
      }
    }

    function send(action) {
      const note = actions.querySelector("textarea")?.value.trim() || "";
      if (action === "return" && !note) return notice("Précisez les modifications demandées.", true);
      if (action === "publish" && !confirm("Publier cette version ? Le visa indépendant devra être demandé séparément.")) return;
      perform(async () => {
        const result = await request("/api/lessons", {
          action, id: row?.id || "", revision: row?.revision || 0, content, note,
        });
        user.rows = [result, ...user.rows.filter((r) => r.id !== result.id || r.version !== result.version)];
        if (view !== pane) return;
        if (action === "publish" && !result.sha256) {
          try {
            const data = await request("/api/lessons");
            if (view !== pane) return;
            user.rows = data.lessons;
          } catch {
            if (view !== pane) return;
            lessons(result.id);
            notice("Version publiée. Actualisez pour consulter son empreinte.");
            return;
          }
        }
        lessons(result.id);
        notice({
          save: "Brouillon enregistré.", submit: "Cours transmis pour relecture.",
          return: "Cours renvoyé à l’auteur.", publish: "Version publiée. Le visa indépendant reste requis.",
        }[action]);
        $("#notice").scrollIntoView({ block: "nearest" });
      });
    }

    if (author && row?.state !== "pending") {
      const label = node("label", row ? "Importer une nouvelle version JSON" : "Cours JSON exporté depuis le studio");
      const file = document.createElement("input");
      file.type = "file";
      file.accept = ".json,application/json";
      label.append(file);
      detail.append(label);
      actions.innerHTML = '<footer><button id="save">Enregistrer le brouillon</button><button id="submit" class="primary">Soumettre</button></footer>';
      actions.hidden = row?.state !== "draft";
      actions.querySelector("#save").onclick = () => send("save");
      actions.querySelector("#submit").onclick = () => send("submit");
      file.onchange = () => {
        const selectedFile = file.files[0];
        if (!selectedFile) return;
        perform(async () => {
          file.value = "";
          if (selectedFile.size > 1000000) throw Error("Fichier trop volumineux. Limite de 1 Mo.");
          let next;
          try { next = JSON.parse(await selectedFile.text()); }
          catch { throw Error("Fichier JSON illisible."); }
          if (view !== pane) return;
          if (next?.schema !== 1 || !Array.isArray(next.blocks) || !next.blocks.length ||
              next.blocks.length > 100 || !next.blocks.every((b) => typeof b?.data?.text === "string" &&
              (!b.data.options || Array.isArray(b.data.options)))) throw Error("Importez un cours JSON du studio.");
          content = next;
          dirty = true;
          actions.hidden = false;
          inspect();
          notice("Fichier chargé. Vérifiez le cours avant de l’envoyer.");
        });
      };
    } else if (!author && row.state === "pending") {
      actions.innerHTML = '<label>Avis du relecteur<textarea maxlength="500" placeholder="Obligatoire pour renvoyer le cours"></textarea></label><footer><button id="return">Renvoyer à l’auteur</button><button id="publish" class="primary">Publier</button></footer>';
      actions.querySelector("textarea").oninput = (e) => { dirty = !!e.target.value.trim(); };
      actions.querySelector("#return").onclick = () => send("return");
      actions.querySelector("#publish").onclick = () => send("publish");
    }
    inspect();
    detail.append(preview, actions);
  }

  if (author) {
    items.set(null, $("#new"));
    $("#new").onclick = () => choose(null);
  }
  for (const row of latest) {
    const button = node("button", "");
    button.append(node("span", states[row.state], "pill"),
      node("small", row.content.level + " · " + row.content.subject + " · v" + row.version), node("strong", row.content.title));
    button.onclick = () => choose(row);
    list.append(button);
    items.set(row, button);
  }
  const subjects = [...new Set(latest.map(r => r.content.subject))].sort((a,b) => a.localeCompare(b,"fr"));
  for (const name of subjects) $("#subject").add(new Option(name, name));
  for (const [name,label] of Object.entries(states)) $("#state").add(new Option(label,name));
  const controls = ["search","subject","level","state"].map(id => $("#" + id));
  const normal = text => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  function filter() {
    const [query, subject, level, state] = user.filters = controls.map(el => el.value);
    const words = normal(query).trim().split(/\s+/);
    let count = 0;
    for (const row of latest) {
      const course = row.content;
      const match = (!subject || subject === course.subject) && (!level || level === course.level)
        && (!state || state === row.state)
        && words.every(word => normal(course.title + " " + course.skill).includes(word));
      items.get(row).hidden = !match;
      if (match) count++;
    }
    $("#matches").textContent = count ? count + (count === 1 ? " cours trouvé" : " cours trouvés") : "Aucun cours trouvé";
    list.scrollTop = 0;
  }
  controls.forEach((el,i) => {
    if (user.filters?.[i]) el.value = user.filters[i];
    if (el.selectedIndex === -1) el.selectedIndex = 0;
    el.oninput = filter;
  });
  $("#reset").onclick = () => {
    for (const el of controls) el.value = "";
    filter();
  };
  filter();
  choose(latest.find(r => r.id === selected) || (author ? null : latest.find(r => !items.get(r).hidden)));
}

$("#corrections").onclick = async () => {
  if (!session || !leave()) return;
  const pane = start("corrections");
  pane.innerHTML = '<h1>Corrigés du BAC</h1><p role="status">Chargement des propositions…</p>';
  try {
    const papers = await request("/api/corrections");
    if (view !== pane) return;
    pane.innerHTML = `
      <h1>Corrigés du BAC</h1>
      <p>Propositions de révision à vérifier. Les épreuves communes sont regroupées par session.</p>
      <div class="support-grid">
        <section>
          <select id="track" aria-label="Série"><option value="">Toutes les séries</option></select>
          <input type="search" id="topic" aria-label="Filtrer les sujets" placeholder="Discipline ou année">
          <p id="count" role="status"></p>
          <div class="support-list"></div>
        </section>
        <article id="solution"></article>
      </div>`;
    const track = $("#track"), topic = $("#topic"), detail = $("#solution");
    const series = new Set(papers.flatMap(p => p.papers.map(r => r.series)));
    for (const label of [...series].sort()) track.add(new Option(label,label));
    const title = p => p.papers[0].subject + " · " + p.papers[0].year;
    const normal = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase();
    const list = pane.querySelector(".support-list");
    function choose(p, button) {
      detail.replaceChildren();
      for (const b of list.children) b.setAttribute("aria-pressed", String(b === button));
      if (!p) return;
      detail.append(node("h2",title(p)));
      if (p.limit) detail.append(node("p",p.limit,"note"));
      const links = node("div","","row");
      for (const r of p.papers) {
        const a = node("a","Sujet " + r.series + " · p. " + r.page);
        const url = new URL(r.url);
        if (url.protocol !== "https:" || !["www.fomesoutra.com","fomesoutra.com"].includes(url.hostname)) continue;
        url.hash = "page=" + r.page;
        a.href = url.href;
        a.target = "_blank";
        a.rel = "noopener noreferrer";
        links.append(a);
      }
      detail.append(links);
      for (const chunk of p.text.split(/^## /m).filter(t => t.trim())) {
        const [heading,...lines] = chunk.split("\n");
        const panel = node("details","");
        panel.append(node("summary",heading),node("p",lines.join("\n"),"support-text"));
        detail.append(panel);
      }
      if (p.image) {
        const img = new Image();
        img.alt = "Planche de correction · " + title(p);
        img.src = "data:image/png;base64," + p.image;
        detail.append(img);
      }
    }
    function filter() {
      list.replaceChildren();
      let n = 0;
      for (const p of papers) {
        const refs = p.papers.filter(r => !track.value || r.series === track.value);
        if (!refs.length || !normal(title(p)).includes(normal(topic.value.trim()))) continue;
        n += refs.length;
        const b = node("button","");
        b.append(node("small",p.papers.map(r => r.series).join(", ") + (p.limit ? " · Partiel" : "")),
          node("strong",title(p)));
        b.onclick = () => choose(p,b);
        list.append(b);
      }
      $("#count").textContent = list.childElementCount + " corrigé(s) · " + n + " fiche(s)";
      if (n) list.firstChild.click();
      else detail.replaceChildren(node("p","Aucune correspondance."));
    }
    track.onchange = topic.oninput = filter;
    filter();
  } catch (e) {
    if (view === pane) pane.replaceChildren(node("p",errorText(e),"note"));
  }
};
