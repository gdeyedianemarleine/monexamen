// Les textes envoyés par les élèves restent dans le DOM de la session courante.
function node(tag, text, cls = "") {
  const item = document.createElement(tag);
  item.className = cls;
  item.textContent = text;
  return item;
}

const date = (value) =>
  new Date(value).toLocaleString("fr-FR", {
    dateStyle: "medium",
    timeStyle: "short",
  });

export function mountSupport(pane, { request, leave, setDirty }) {
  pane.className = "support-panel";
  pane.innerHTML = `
    <div class="row">
      <h1>Assistance aux élèves</h1>
      <button id="support-refresh">Actualiser</button>
    </div>
    <p class="muted">Les demandes ouvertes apparaissent en premier. Une réponse clôt la demande.</p>
    <p role="status" id="support-status"></p>
    <div class="support-grid">
      <section aria-label="Demandes">
        <div class="row"><h2>Demandes</h2><small id="support-count"></small></div>
        <div class="support-list"></div>
        <footer>
          <button id="support-prev">Précédent</button>
          <button id="support-next">Suivant</button>
        </footer>
      </section>
      <article id="support-detail" aria-label="Détail de la demande" hidden></article>
    </div>`;
  const find = (selector) => pane.querySelector(selector);
  const status = find("#support-status");
  const list = find(".support-list");
  const detail = find("#support-detail");
  const prev = find("#support-prev");
  const next = find("#support-next");
  const refresh = find("#support-refresh");
  let tickets = [], offset = 0, more = false, busy = false;

  function lock(value) {
    busy = value;
    pane.setAttribute("aria-busy", String(value));
    for (const el of pane.querySelectorAll("button, textarea")) el.disabled = value;
    prev.disabled = value || !offset;
    next.disabled = value || !more;
  }

  function select(ticket) {
    setDirty(false);
    for (const [i, item] of Array.from(list.children).entries()) {
      item.setAttribute("aria-pressed", String(tickets[i] === ticket));
    }
    detail.hidden = false;
    detail.replaceChildren(
      node("small", "Reçue le " + date(ticket.createdAt)),
      node("h2", ticket.subject),
      node("p", ticket.message, "support-text"),
    );
    if (ticket.status === "closed") {
      detail.append(
        node("h3", "Réponse envoyée le " + date(ticket.updatedAt)),
        node("p", ticket.reply, "support-text support-answer"),
      );
      return;
    }
    const form = node("form", "");
    form.innerHTML = `
      <label>Réponse à l’élève
        <textarea required maxlength="2000" rows="6" id="support-reply"
          placeholder="Indiquez les étapes à suivre, sans demander de mot de passe."></textarea>
      </label>
      <footer>
        <small>0 / 2 000</small>
        <button class="primary" type="submit">Envoyer et clôturer</button>
      </footer>
      <p role="alert"></p>`;
    const reply = form.querySelector("textarea");
    const error = form.querySelector('[role="alert"]');
    reply.oninput = () => {
      setDirty(Boolean(reply.value.trim()));
      form.querySelector("small").textContent = reply.value.length + " / 2 000";
      error.textContent = "";
    };
    form.onsubmit = async (event) => {
      event.preventDefault();
      if (busy) return;
      const text = reply.value.trim();
      if (!text) {
        error.textContent = "Saisissez une réponse avant de l’envoyer.";
        reply.focus();
        return;
      }
      lock(true);
      status.textContent = "Envoi en cours…";
      try {
        const result = await request({ action: "reply", id: ticket.id, reply: text });
        const index = tickets.indexOf(ticket);
        tickets[index] = result.ticket;
        const updated = listItem(result.ticket);
        list.children[index].replaceWith(updated);
        select(result.ticket);
        status.textContent = "Réponse envoyée. La demande est close.";
        // La clôture peut déplacer le ticket et faire avancer le premier
        // élément de la page suivante. Recharger avant de continuer à paginer.
        if (more || offset) {
          try {
            const page = await request({ action: "queue", offset });
            showList(page, offset);
            for (const [i, item] of Array.from(list.children).entries()) {
              item.setAttribute("aria-pressed", String(tickets[i].id === ticket.id));
            }
          } catch {
            status.textContent += " Actualisez pour mettre à jour la liste.";
          }
        }
      } catch (e) {
        status.textContent = "";
        error.textContent = e instanceof TypeError
          ? "Envoi non confirmé. Vérifiez la connexion et actualisez les demandes."
          : e.message;
      } finally {
        lock(false);
      }
    };
    detail.append(form);
  }

  function listItem(ticket) {
    const item = node("button", "");
    const open = ticket.status === "open";
    item.append(
      node("span", open ? "Ouverte" : "Close", open ? "pill" : "pill support-closed"),
      node("small", date(ticket.createdAt)),
      node("strong", ticket.subject),
    );
    item.onclick = () => {
      if (busy || item.getAttribute("aria-pressed") === "true" || !leave()) return;
      status.textContent = "";
      select(ticket);
      if (matchMedia("(max-width: 760px)").matches) {
        detail.scrollIntoView({ block: "start" });
      }
    };
    return item;
  }

  function showList(result, start) {
    tickets = result.tickets;
    more = result.more;
    offset = start;
    list.replaceChildren(...tickets.map(listItem));
    find("#support-count").textContent = tickets.length
      ? `${offset + 1} à ${offset + tickets.length}`
      : "";
  }

  async function load(start) {
    if (busy || !leave()) return;
    lock(true);
    status.textContent = "Chargement des demandes…";
    try {
      const result = await request({ action: "queue", offset: start });
      showList(result, start);
      setDirty(false);
      status.textContent = tickets.length ? "" : "Aucune demande à afficher.";
      detail.hidden = !tickets.length;
      detail.replaceChildren();
      if (tickets.length) select(tickets[0]);
    } catch (e) {
      status.textContent = e instanceof TypeError
        ? "Connexion indisponible. Réessayez avec Actualiser."
        : e.message;
    } finally {
      lock(false);
    }
  }
  refresh.onclick = () => load(0);
  prev.onclick = () => load(Math.max(0, offset - 50));
  next.onclick = () => load(offset + 50);
  load(0);
}
