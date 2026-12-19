// ZIP classique. Lecture bornée du répertoire, puis d’un seul document à la fois.
// Aucun chemin d’archive ne devient un chemin de fichier ou une URL.
const MiB = 1024 * 1024;
const decoder = new TextDecoder("utf-8", { fatal: true });
const legacy = new TextDecoder("windows-1252");
const crcTable = Uint32Array.from({ length: 256 }, (_, i) => {
  let n = i;
  for (let j = 0; j < 8; j++) n = n & 1 ? (n >>> 1) ^ 0xedb88320 : n >>> 1;
  return n;
});
function check(ok, message = "Archive ZIP incomplète ou non prise en charge.") {
  if (!ok) throw Error(message);
}
function pathOf(bytes, flags) {
  let name;
  try {
    name = decoder.decode(bytes);
  } catch {
    check(!(flags & 2048), "Nom UTF-8 incorrect.");
    name = legacy.decode(bytes);
  }
  return name.normalize("NFC");
}
async function view(file, offset, length) {
  check(offset >= 0 && length >= 0 && offset + length <= file.size);
  return new DataView(await file.slice(offset, offset + length).arrayBuffer());
}
const u16 = (v, p) => v.getUint16(p, true);
const u32 = (v, p) => v.getUint32(p, true);

export async function inspectZip(file) {
  check(
    /\.zip$/i.test(file.name) &&
      file.size >= 22 &&
      file.size <= 2048 * MiB &&
      file.name.length <= 180,
    "Choisissez un ZIP classique de 2 Gio maximum, avec un nom de 180 caractères au plus.",
  );
  const tailSize = Math.min(file.size, 65557);
  const tail = await view(file, file.size - tailSize, tailSize);
  let end = tailSize - 22;
  while (
    end >= 0 &&
    (u32(tail, end) !== 0x06054b50 ||
      end + 22 + u16(tail, end + 20) !== tailSize)
  )
    end--;
  check(end >= 0);
  const count = u16(tail, end + 10),
    bytes = u32(tail, end + 12),
    start = u32(tail, end + 16);
  check(
    !u16(tail, end + 4) &&
      !u16(tail, end + 6) &&
      u16(tail, end + 8) === count &&
      start + bytes === file.size - tailSize + end,
    "ZIP multivolume, ZIP64 ou répertoire invalide.",
  );
  check(
    count <= 5000 && bytes <= 8 * MiB,
    "Limite de 5 000 entrées et de 8 Mio de répertoire ZIP.",
  );
  const directory = await view(file, start, bytes);
  const entries = [],
    names = new Set();
  let pos = 0;
  for (let i = 0; i < count; i++) {
    check(
      pos + 46 <= bytes &&
        u32(directory, pos) === 0x02014b50 &&
        !u16(directory, pos + 34),
    );
    const length = u16(directory, pos + 28),
      flags = u16(directory, pos + 8);
    const next =
      pos + 46 + length + u16(directory, pos + 30) + u16(directory, pos + 32);
    check(next <= bytes && length > 0 && length <= 2048);
    const path = pathOf(
      new Uint8Array(directory.buffer, pos + 46, length),
      flags,
    );
    const entry = {
      path,
      flags,
      method: u16(directory, pos + 10),
      crc: u32(directory, pos + 16),
      compressed: u32(directory, pos + 20),
      size: u32(directory, pos + 24),
      offset: u32(directory, pos + 42),
      end: start,
    };
    const mode = u32(directory, pos + 38) >>> 28;
    pos = next;
    if (path.endsWith("/") || /^__MACOSX\/|(^|\/)\._/.test(path)) continue;
    const canonical = path.toLowerCase();
    if (
      path.length > 450 ||
      /[\\:\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]/.test(path) ||
      path.split("/").some((s) => ["", ".", ".."].includes(s.trim())) ||
      (mode && mode !== 8) ||
      names.has(canonical)
    )
      entry.error = "Chemin, lien ou doublon refusé";
    else if (!/\.(pdf|docx?|png|jpe?g|webp)$/i.test(path))
      entry.error = "Format ignoré";
    else if (flags & ~0x80e || ![0, 8].includes(entry.method))
      entry.error = "Fichier chiffré ou compression incompatible";
    else if (
      !entry.size ||
      !entry.compressed ||
      entry.size > 8 * MiB ||
      entry.compressed > 9 * MiB ||
      entry.size > 200 * entry.compressed
    )
      entry.error = "Fichier vide, trop compressé ou supérieur à 8 Mio";
    names.add(canonical);
    entries.push(entry);
  }
  check(pos === bytes);
  return entries;
}

export async function unpack(file, entry) {
  const { offset, compressed, size, end, path, method, flags, crc } = entry;
  check(!entry.error, "Entrée refusée.");
  const header = await view(file, offset, 30);
  const len = u16(header, 26),
    start = offset + 30 + len + u16(header, 28);
  check(
    u32(header, 0) === 0x04034b50 &&
      len <= 2048 &&
      start + compressed <= end &&
      flags === u16(header, 6) &&
      method === u16(header, 8) &&
      (flags & 8 ||
        (u32(header, 14) === crc &&
          u32(header, 18) === compressed &&
          u32(header, 22) === size)),
  );
  check(
    pathOf(
      new Uint8Array((await view(file, offset + 30, len)).buffer),
      flags,
    ) === path,
  );
  let stream = file.slice(start, start + compressed).stream();
  if (method === 8) {
    try {
      stream = stream.pipeThrough(new DecompressionStream("deflate-raw"));
    } catch {
      throw Error("Utilisez un navigateur récent ou un ZIP sans compression.");
    }
  }
  const reader = stream.getReader(),
    output = new Uint8Array(size);
  let written = 0,
    sum = 0xffffffff;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      check(written + value.length <= size, "Taille décompressée invalide.");
      output.set(value, written);
      written += value.length;
      for (const byte of value)
        sum = crcTable[(sum ^ byte) & 255] ^ (sum >>> 8);
    }
  } finally {
    await reader.cancel();
  }
  check(
    written === size && (sum ^ 0xffffffff) >>> 0 === crc,
    "Contrôle d’intégrité ZIP incorrect.",
  );
  return new Blob([output]);
}

const words = (path) =>
  path
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
export function classify(path, subjects) {
  const title = path
    .split("/")
    .pop()
    .replace(/\.[^.]+$/, "");
  const name = words(path).replace(/\b(tle|terminale)(?=[abcdefg])/, "$1 ");
  const level = /\b(bepc|3e|3eme|troisieme)\b/.test(name)
    ? "BEPC"
    : /\b(bac|tle|terminale)\b/.test(name)
      ? "BAC"
      : "";
  const series =
    level === "BEPC"
      ? "3e"
      : name
          .match(
            /\b(?:bac|serie|tle|terminale)\s+(?:serie\s+)?(a[12]?|[bcde]|f[1234]?|g[12]|gc2)\b/,
          )?.[1]
          .toUpperCase() || "";
  const aliases = [
    [/\b(tice|info)\b/, "Informatique"],
    [/\bmaths?\b/, "Mathématiques"],
    [/\b(?:pc|physique chimie)\b/, "Physique-Chimie"],
    [/\bsvt\b/, "Sciences de la Vie et de la Terre"],
    [/\b(?:hg|histoire geo)\b/, "Histoire-Géographie"],
    [/\bphilo\b/, "Philosophie"],
  ];
  let subject = "",
    kind = "";
  // Un fichier "Sujet" doit primer sur le dossier "Sujets et corrigés".
  for (const segment of path.split("/").reverse()) {
    const terms = words(segment);
    const exact = subjects
      .filter((s) => (" " + terms + " ").includes(" " + words(s) + " "))
      .sort((a, b) => b.length - a.length);
    const alias = aliases.find(([re]) => re.test(terms))?.[1];
    if (!subject) subject = exact[0] || (subjects.includes(alias) ? alias : "");
    const correction =
      /\b(corriges?|corrections?|baremes?|solutions?|corr)\b/.test(terms);
    const paper = /\b(sujets?|epreuves?)\b/.test(terms);
    if (!kind && correction !== paper) kind = correction ? "Corrigé" : "Sujet";
    if (!kind && !paper && !correction) {
      if (/\b(quiz|qcm)\b/.test(terms)) kind = "Quiz";
      else if (/\b(devoirs?|interrogations?|partiels?)\b/.test(terms)) kind = "Devoir";
      else if (/\b(exercices?|td)\b/.test(terms)) kind = "Exercice";
      else if (/\b(cours|lecons?|manuels?)\b/.test(terms)) kind = "Cours";
    }
  }
  const pairKey = words(title)
    .replace(
      /\b(sujets?|epreuves?|corriges?|corrections?|baremes?|solutions?|corr)\b/g,
      "",
    )
    .replace(/ +/g, " ")
    .trim();
  return {
    level,
    series,
    kind: kind || "Sujet",
    subject,
    title: title.slice(0, 180),
    pairKey,
  };
}
