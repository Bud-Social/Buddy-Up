import type { Post } from '@/types/post';

/**
 * Replace posts already in the list with their fresh payloads (same id),
 * preserving on-screen order. Used by the feed poll so live metrics
 * (reactions, comments, live workout data) update without a page reload.
 * New ids in `incoming` are NOT inserted here — callers decide whether
 * they belong in a "new posts" pill or at the end of a paginated list.
 */
export function replacePostsById(posts: Post[], incoming: Post[]): Post[] {
  if (posts.length === 0 || incoming.length === 0) return posts;
  const byId = new Map(incoming.map((p) => [p.id, p]));
  let changed = false;
  const next = posts.map((p) => {
    const fresh = byId.get(p.id);
    if (fresh && fresh !== p) changed = true;
    return fresh ?? p;
  });
  return changed ? next : posts;
}

/** Replace existing posts by id and append any ids not already present. */
export function mergePostsById(posts: Post[], incoming: Post[]): Post[] {
  const seen = new Set(posts.map((p) => p.id));
  const unseen = incoming.filter((p) => !seen.has(p.id));
  const replaced = replacePostsById(posts, incoming);
  return unseen.length > 0 ? [...replaced, ...unseen] : replaced;
}
