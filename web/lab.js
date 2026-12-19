// SI units. The phase in [0, 1] selects a position on a wire, flight or curve.
const models = new Map([
  [
    "lens",
    {
      title: "Lentille convergente",
      intro:
        "Règle la focale à 25 cm, puis déplace l’écran pour obtenir une tache de diamètre minimal.",
      controls: [
        ["Focale f′", 10, 50, 1, 20, "cm"],
        ["Distance écran", 10, 50, 1, 30, "cm"],
      ],
      phase: "Trajet des rayons",
      note: "Lentille mince dans l’air. Un faisceau parallèle de 10 mm de diamètre converge en F′. L’échelle verticale est amplifiée. Le tracé est progressif, sans simulation de la vitesse de la lumière. Diffraction et aberrations négligées.",
      question: "Quelle est la vergence pour f′ = 20 cm ?",
      choices: ["+5 δ", "+0,05 δ", "+20 δ"],
      correct: 0,
      why: "20 cm = 0,20 m. C = 1 / 0,20 = +5 dioptries.",
    },
  ],
  [
    "foodweb",
    {
      title: "Réseau du manioc",
      intro:
        "Réduis le nombre d’oiseaux à zéro. Compare les effectifs de chenilles au jour 30, à nombre de lézards constant.",
      controls: [
        ["Oiseaux", 0, 4, 1, 2, ""],
        ["Lézards", 0, 4, 1, 1, ""],
      ],
      phase: "Jour",
      note: "Manioc → chenilles → oiseaux et lézards. La flèche signifie « est mangé par ». Modèle fictif à prédateurs fixes. Chaque jour, la variation relative des chenilles vaut 0,15 × (1 − effectif / 200) − 0,03 × oiseaux − 0,02 × lézards. Les hypothèses et les paramètres demanderaient une vérification sur le terrain.",
      question: "Qui consomme directement le manioc dans ce modèle ?",
      choices: ["Le lézard", "La chenille", "L’oiseau"],
      correct: 1,
      why: "La chenille se nourrit des feuilles. L’oiseau et le lézard sont ici ses prédateurs.",
    },
  ],
  [
    "ohm",
    {
      title: "Circuit en courant continu",
      intro:
        "Double la résistance à tension constante. Observe le courant et la puissance dissipée.",
      controls: [
        ["Tension U", 0, 12, 1, 6, "V"],
        ["Résistance R", 10, 100, 5, 20, "Ω"],
      ],
      phase: "Position des repères",
      note: "Source et ampèremètre idéaux, conducteur ohmique à température constante. Les points indiquent le sens conventionnel du courant. Leur vitesse est illustrative.",
      question: "À 6 V, quel courant traverse 20 Ω ?",
      choices: ["0,03 A", "0,30 A", "3,00 A"],
      correct: 1,
      why: "I = U / R = 6 / 20 = 0,30 A.",
    },
  ],
  [
    "projectile",
    {
      title: "Trajectoire et énergie",
      intro:
        "Lance une balle à 30°, puis à 60°, à vitesse initiale identique. Compare la portée et la hauteur maximale.",
      controls: [
        ["Vitesse initiale", 10, 24, 1, 20, "m/s"],
        ["Angle de tir", 15, 75, 1, 45, "°"],
      ],
      phase: "Temps de vol",
      note: "Masse de 1 kg, sol horizontal, sans frottement. g = 9,81 m/s². Énergie potentielle nulle au sol. Les composantes horizontale et verticale de la vitesse sont représentées par des flèches.",
      question:
        "À vitesse initiale donnée, quel angle maximise la portée sur ce terrain ?",
      choices: ["30°", "60°", "45°"],
      correct: 2,
      why: "La portée vaut v₀² sin(2θ) / g. Le sinus atteint 1 pour 2θ = 90°.",
    },
  ],
  [
    "derivative",
    {
      title: "Pente de la tangente",
      intro:
        "Fais glisser le point sur la courbe de f(x) = x³ − ax. Repère les deux tangentes horizontales.",
      controls: [["Coefficient a", 1, 5, 1, 4, ""]],
      phase: "Abscisse x",
      note: "La droite orange est tangente à la courbe bleue. Les deux points blancs correspondent à x = ±√(a/3). Unités graphiques différentes sur les deux axes.",
      question: "Pour a = 4, que vaut la dérivée en x = 2 ?",
      choices: ["8", "0", "12"],
      correct: 0,
      why: "f′(x) = 3x² − a, donc f′(2) = 3 × 4 − 4 = 8.",
    },
  ],
]);

const n = (v, digits = 2) =>
  (Math.abs(v) < 0.5 * 10 ** -digits ? 0 : v).toFixed(digits).replace(".", ",");
export function sampleLab(model, a, b, phase) {
  if (model === "lens") {
    const power = 100 / a,
      diameter = 10 * Math.abs(1 - b / a);
    return {
      duration: 4,
      power,
      diameter,
      screen: b,
      values: [
        "C = 1/f′ = +" + n(power) + " dioptries",
        "Tache sur l’écran · " + n(diameter) + " mm",
        b === a
          ? "Écran au foyer F′"
          : b < a
            ? "Écran avant F′"
            : "Écran après F′",
      ],
    };
  }
  if (model === "foodweb") {
    const counts = [50],
      day = Math.round(phase * 30);
    for (let i = 0; i < 30; i++) {
      const c = counts[i];
      counts.push(c * (1 + 0.15 * (1 - c / 200) - 0.03 * a - 0.02 * b));
    }
    return {
      duration: 9,
      counts,
      day,
      birds: a,
      lizards: b,
      values: [
        "Chenilles au jour " + day + " ≈ " + n(counts[day], 0),
        "Départ · 50  /  Jour 30 ≈ " + n(counts[30], 0),
      ],
    };
  }
  if (model === "ohm") {
    const current = a / b,
      power = a * current;
    return {
      current,
      power,
      duration: current ? 1.2 / current : Infinity,
      values: [
        "I = U/R = " + n(current, 3) + " A",
        "P = UI = " + n(power, 3) + " W",
      ],
    };
  }
  if (model === "projectile") {
    const g = 9.81,
      radians = (b * Math.PI) / 180;
    const vx = a * Math.cos(radians),
      initialY = a * Math.sin(radians);
    const duration = (2 * initialY) / g,
      time = phase * duration;
    const vy = initialY - g * time,
      x = vx * time,
      y = Math.max(0, 0.5 * g * time * (duration - time));
    const range = vx * duration,
      height = initialY ** 2 / (2 * g);
    const kinetic = (vx ** 2 + vy ** 2) / 2,
      potential = g * y;
    return {
      time,
      vx,
      vy,
      x,
      y,
      duration,
      range,
      height,
      kinetic,
      potential,
      values: [
        "x = " + n(x) + " m · y = " + n(y) + " m",
        "vₓ = " + n(vx) + " m/s · vᵧ = " + n(vy) + " m/s",
        "Portée " + n(range) + " m · Sommet " + n(height) + " m",
        "E꜀ = " + n(kinetic) + " J · Eₚ = " + n(potential) + " J",
        "Énergie totale " + n(kinetic + potential) + " J",
      ],
    };
  }
  if (model !== "derivative") throw new RangeError("Modèle inconnu");
  const x = 4 * phase - 2,
    y = x ** 3 - a * x,
    slope = 3 * x ** 2 - a;
  return {
    x,
    y,
    slope,
    duration: 8,
    values: [
      "f(x) = " + n(y),
      "f′(x) = " + n(slope),
      "Tangente horizontale en x ≈ ±" + n(Math.sqrt(a / 3), 3),
    ],
  };
}

const blue = "#83dafa",
  white = "#f8fafc",
  amber = "#ffbe64",
  dim = "#a4b8d2";
function draw(ctx, model, a, phase, s) {
  ctx.setTransform(3, 0, 0, 3, 0, 0);
  ctx.fillStyle = "#111e40";
  ctx.fillRect(0, 0, 360, 210);
  ctx.lineCap = "round";
  function line(x, y, u, v, color = white, w = 2) {
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(u, v);
    ctx.strokeStyle = color;
    ctx.lineWidth = w;
    ctx.stroke();
  }
  function dot(x, y, r, color) {
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, 2 * Math.PI);
    ctx.fill();
  }
  function text(t, x, y, c = dim) {
    ctx.textAlign = "center";
    ctx.fillStyle = c;
    ctx.font = "600 13px system-ui";
    ctx.fillText(t, x, y);
  }
  function arrow(x, y, dx, dy) {
    if (Math.hypot(dx, dy) < 4) return;
    const theta = Math.atan2(dy, dx),
      u = x + dx,
      v = y + dy;
    line(x, y, u, v, amber);
    for (const angle of [theta - 0.5, theta + 0.5])
      line(u, v, u - 5 * Math.cos(angle), v - 5 * Math.sin(angle), amber);
  }
  if (model === "lens") {
    const screen = 108 + s.screen * 4.5,
      focus = 108 + a * 4.5;
    line(12, 105, 348, 105, dim, 1);
    line(108, 30, 108, 180, blue, 4);
    for (const d of [-1, 1]) {
      line(108, 30, 108 + 10 * d, 44, blue, 3);
      line(108, 180, 108 + 10 * d, 166, blue, 3);
    }
    line(screen, 20, screen, 190, white, 3);
    for (const h of [-20, -10, 0, 10, 20]) {
      line(12, 105 + h, 108, 105 + h, amber, 1.4);
      line(108, 105 + h, screen, 105 + h * (1 - s.screen / a), amber, 1.4);
      const x = 12 + (screen - 12) * phase;
      dot(x, 105 + h * (1 - Math.max(0, x - 108) / (4.5 * a)), 3, white);
    }
    dot(focus, 105, 4, blue);
    text("F′", focus + 10, 94, blue);
    text("O", 99, 122, blue);
    text("Écran", screen, 16, white);
    text("Lentille", 108, 202, blue);
    return;
  }
  if (model === "foodweb") {
    text("Manioc", 35, 42, white);
    text("Chenilles", 160, 42, white);
    text("Oiseaux × " + s.birds, 298, 25, white);
    text("Lézards × " + s.lizards, 298, 61, white);
    arrow(68, 37, 50, 0);
    if (s.birds) arrow(201, 37, 43, -16);
    if (s.lizards) arrow(201, 37, 43, 19);
    const px = (i) => 36 + i * 10,
      py = (value) => 178 - value * 0.45;
    for (const count of [0, 100, 200]) {
      line(36, py(count), 336, py(count), "#344262", 1);
      text(String(count), 16, py(count) + 4);
    }
    text("Chenilles", 75, 82);
    text("Jour", 183, 202);
    for (const day of [0, 10, 20, 30]) text(String(day), px(day), 197);
    for (let i = 1; i <= 30; i++)
      line(
        px(i - 1),
        py(s.counts[i - 1]),
        px(i),
        py(s.counts[i]),
        i <= s.day ? blue : dim,
        i <= s.day ? 3 : 1,
      );
    dot(px(s.day), py(s.counts[s.day]), 5, amber);
    return;
  }
  if (model === "ohm") {
    line(45, 50, 315, 50);
    line(315, 50, 315, 165);
    line(315, 165, 45, 165);
    line(45, 50, 45, 99);
    line(45, 113, 45, 165);
    line(26, 99, 64, 99, amber, 4);
    line(36, 113, 54, 113, blue, 4);
    text("+", 22, 88, amber);
    text("−", 22, 128, blue);
    text("U", 73, 110);
    text("R", 180, 24);
    ctx.fillStyle = amber;
    ctx.fillRect(135, 37, 90, 26);
    text("P = UI", 180, 55, "#111e40");
    dot(315, 106, 20, blue);
    dot(315, 106, 17, "#111e40");
    text("A", 315, 111, white);
    if (s.current) {
      for (let i = 0; i < 3; i++) {
        const x = (i + phase) * 30;
        dot(45 + x, 50, 4, blue);
        dot(225 + x, 50, 4, blue);
        for (let j = 0; j < 3; j++) dot(315 - x - j * 90, 165, 4, blue);
      }
      arrow(60, 30, 50, 0);
      text("I", 85, 20, amber);
    } else text("I = 0", 85, 30);
    text("Ampèremètre", 281, 195);
    return;
  }
  if (model === "projectile") {
    for (let i = 0; i <= 6; i++) {
      if (i % 2 === 0) {
        line(36, 172 - 25 * i, 336, 172 - 25 * i, "#344262", 1);
        text(String(i * 5), 16, 177 - 25 * i);
      }
      line(36 + 50 * i, 22, 36 + 50 * i, 172, "#344262", 1);
      text(String(i * 10), 36 + 50 * i, 191);
    }
    text("x (m)", 299, 205);
    text("y (m)", 44, 15);
    line(36, 172, 336, 172, dim);
    line(36, 22, 36, 172, dim);
    ctx.beginPath();
    ctx.moveTo(36, 172);
    ctx.quadraticCurveTo(
      36 + s.range * 2.5,
      172 - 10 * s.height,
      36 + s.range * 5,
      172,
    );
    ctx.strokeStyle = blue;
    ctx.lineWidth = 2.5;
    ctx.stroke();
    const x = 36 + s.x * 5,
      y = 172 - s.y * 5;
    arrow(x, y, s.vx * 1.35, 0);
    arrow(x, y, 0, -s.vy * 1.35);
    dot(x, y, 6, amber);
    return;
  }
  const px = (x) => 180 + x * 76,
    py = (y) => 105 - y * 11;
  for (let i = -2; i <= 2; i++) {
    line(px(i), 14, px(i), 196, i === 0 ? dim : "#344262", 1);
    if (i !== 0) text(String(i), px(i), 123);
  }
  for (let i = -8; i <= 8; i += 2) {
    line(28, py(i), 332, py(i), i === 0 ? dim : "#344262", 1);
    if (i !== 0) text(String(i), 14, py(i) + 4);
  }
  text("x", 346, 109);
  text("y", 194, 13);
  ctx.beginPath();
  ctx.moveTo(px(-2), py(-8 + 2 * a));
  for (let i = 1; i <= 200; i++) {
    const x = -2 + i / 50;
    ctx.lineTo(px(x), py(x ** 3 - a * x));
  }
  ctx.lineWidth = 3;
  ctx.strokeStyle = blue;
  ctx.stroke();
  line(
    px(-2),
    py(s.y + s.slope * (-2 - s.x)),
    px(2),
    py(s.y + s.slope * (2 - s.x)),
    amber,
  );
  for (const x of [-Math.sqrt(a / 3), Math.sqrt(a / 3)])
    dot(px(x), py(x ** 3 - a * x), 4, white);
  dot(px(s.x), py(s.y), 6, amber);
}

export function mountLab(element, model) {
  const config = models.get(model);
  if (!config) {
    element.textContent = "Simulation incompatible.";
    return;
  }
  const panel = document.createElement("div");
  panel.className = "mission-lab";
  element.replaceChildren(panel);
  panel.innerHTML = `<h4>${config.title}</h4><p>${config.intro}</p>
  <canvas width="1080" height="630" aria-hidden="true"></canvas>
  <div class="lab-values"></div>
  ${[...config.controls, [config.phase, 0, 1000, 1, 0, ""]]
    .map(
      ([name, min, max, step, v]) =>
        `<label>${name}<strong></strong><input type="range" min="${min}" max="${max}" step="${step}" value="${v}"></label>`,
    )
    .join("")}
  <div class="lab-actions"><button type="button" class="primary">Animer</button><button type="button">Réinitialiser</button></div>
  <p class="lab-note">${config.note}</p><details><summary>Teste ta compréhension</summary><p>${config.question}</p>
  <div class="lab-actions">${config.choices.map((v) => '<button type="button">' + v + "</button>").join("")}</div>
  <p role="status"></p></details>`;
  const ctx = panel.querySelector("canvas").getContext("2d");
  const meters = panel.querySelector(".lab-values");
  const sliders = [...panel.querySelectorAll("input")],
    labels = panel.querySelectorAll("strong");
  const [play, reset, ...buttons] = panel.querySelectorAll("button");
  const answer = panel.querySelector("[role=status]");
  const cursor = sliders.at(-1);
  let frame,
    phase = 0,
    last = 0,
    duration;
  function render() {
    const a = sliders[0].valueAsNumber,
      b = sliders[1].valueAsNumber;
    const s = sampleLab(model, a, b, phase);
    duration = s.duration;
    draw(ctx, model, a, phase, s);
    meters.textContent = s.values.join("\n");
    cursor.value = String(phase * 1000);
    sliders.forEach((input, i) => {
      const value =
        input === cursor
          ? model === "foodweb"
            ? String(s.day)
            : model === "projectile"
              ? n(s.time) + " s"
              : model === "derivative"
                ? n(s.x)
                : n(100 * phase, 0) + " %"
          : input.value + " " + config.controls[i][5];
      labels[i].textContent = value;
      input.setAttribute("aria-valuetext", value);
    });
    play.disabled = !Number.isFinite(duration);
    if (!frame) play.textContent = phase === 1 ? "Rejouer" : "Animer";
  }
  function pause() {
    cancelAnimationFrame(frame);
    frame = null;
    play.textContent = phase === 1 ? "Rejouer" : "Animer";
  }
  function animate(now) {
    if (!panel.isConnected) {
      pause();
      return;
    }
    phase += Math.max(0, now - last) / (duration * 1000);
    last = now;
    if (model === "ohm") phase %= 1;
    if (phase >= 1) {
      phase = 1;
      pause();
    } else frame = requestAnimationFrame(animate);
    render();
  }
  play.onclick = () => {
    if (frame) {
      pause();
      return;
    }
    if (phase === 1) phase = 0;
    last = performance.now();
    frame = requestAnimationFrame(animate);
    play.textContent = "Pause";
  };
  sliders.forEach(
    (input) =>
      (input.oninput = () => {
        pause();
        if (input === cursor) phase = input.valueAsNumber / 1000;
        render();
      }),
  );
  buttons.forEach(
    (button, i) =>
      (button.onclick = () => {
        answer.textContent =
          (i === config.correct ? "Exact ! " : "À revoir. ") + config.why;
      }),
  );
  reset.onclick = () => {
    pause();
    phase = 0;
    sliders.forEach((input) => (input.value = input.defaultValue));
    answer.textContent = "";
    panel.querySelector("details").open = false;
    render();
  };
  render();
  return pause;
}
