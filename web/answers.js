// Mêmes règles que mobile/lib/answers.dart : garder les deux fichiers alignés.
const languages = new Set(["Français", "Anglais", "Espagnol", "Allemand"]);
const accents = {
  à: "a",
  â: "a",
  ä: "a",
  á: "a",
  ç: "c",
  é: "e",
  è: "e",
  ê: "e",
  ë: "e",
  î: "i",
  ï: "i",
  í: "i",
  ô: "o",
  ö: "o",
  ó: "o",
  ù: "u",
  û: "u",
  ü: "u",
  ú: "u",
  ñ: "n",
  œ: "oe",
  æ: "ae",
  ß: "ss",
};

const clean = (value) =>
  value
    .toLowerCase()
    .replace(/[’‘ʼ`´]/g, "'")
    .replace(/[−–—‑]/g, "-")
    .replace(/\s+/g, " ")
    .trim()
    .replace(/\s*[.!;,]$/, "")
    .trim();

function readNumber(text) {
  return /^[+-]? ?(\d+|\d{1,3}( \d{3})+)([.,]\d+)?$/.test(text)
    ? Number(text.replaceAll(" ", "").replace(",", "."))
    : null;
}

const strip = (value) =>
  [...value].map((letter) => accents[letter] ?? letter).join("");

export function acceptsAnswer(given, expected, subject) {
  const own = clean(given),
    target = clean(expected);
  if (!own) return false;
  if (own === target) return true;
  const a = readNumber(own),
    b = readNumber(target);
  if (a !== null && b !== null) return a === b;
  return Boolean(
    subject && !languages.has(subject) && strip(own) === strip(target),
  );
}
