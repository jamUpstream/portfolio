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
