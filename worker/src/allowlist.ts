const allowedPaths: RegExp[] = [
  /^\/verses\/by_key\/[0-9]+:[0-9]+$/,
  /^\/verses\/by_page\/[0-9]+$/,
  /^\/verses\/by_chapter\/[0-9]+$/,
  /^\/chapters(\/[0-9]+)?$/,
  /^\/resources\/sync$/,
  /^\/resources\/snapshots\/[a-z_]+\/[0-9]+$/,
  /^\/resources\/chapter_reciters$/,
  /^\/resources\/translations$/,
  /^\/resources\/tafsirs$/,
  /^\/resources\/word_by_word_translations$/,
  /^\/tafsirs\/[0-9]+\/by_ayah\/[0-9]+:[0-9]+$/,
  /^\/tafsirs\/[0-9]+\/by_chapter\/[0-9]+$/,
  /^\/chapter_recitations\/[0-9]+\/[0-9]+$/,
  /^\/recitations\/[0-9]+\/[0-9]+$/,
];

export function normalisePath(pathname: string): string {
  let path = pathname;
  if (path.startsWith("/qf")) path = path.slice(3);
  if (!path.startsWith("/")) path = `/${path}`;
  return path;
}

export function isAllowed(pathname: string): boolean {
  const path = normalisePath(pathname).replace(/\/+$/, "");
  return allowedPaths.some((pattern) => pattern.test(path));
}

export function upstreamPath(pathname: string): string {
  return `/content/api/v4${normalisePath(pathname)}`;
}
