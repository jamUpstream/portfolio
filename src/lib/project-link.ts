export function projectLink(value: string | null | undefined) {
  if (!value || !/^https?:\/\//i.test(value) || /[\s\\]/.test(value)) return null;
  try {
    const url = new URL(value);
    return url.username || url.password ? null : url;
  } catch {
    return null;
  }
}

export function normalizeProjectLink(value: string) {
  const input = value.trim();
  const absolute = projectLink(input);
  if (absolute) return absolute.href;

  // A bare domain gets HTTPS. Relative paths and other URL schemes are rejected.
  if (!/^[^:/?#@\s\\]+\.[^:/?#@\s\\]+(?=[:/?#]|$)/.test(input)) return null;
  return projectLink(`https://${input}`)?.href ?? null;
}

export function studioHref(value: string | null | undefined, local = false) {
  const href = value && normalizeProjectLink(value);
  if (!href) return null;
  const url = new URL(href);
  if (url.protocol === "https:") return href;
  return local && ["localhost", "127.0.0.1", "[::1]"].includes(url.hostname) ? href : null;
}
