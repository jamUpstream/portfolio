export function projectSlug(name: string) {
  const text = name.trim();
  const ascii = text.normalize("NFKD").replace(/\p{Diacritic}/gu, "").toLowerCase()
    .replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  if (ascii) return ascii.slice(0, 80).replace(/-$/, "");
  if (!text) return "";

  const codePoints = Array.from(text.normalize("NFKC")).slice(0, 10).map(character => character.codePointAt(0)!.toString(16));
  return `project-${codePoints.join("-")}`;
}
