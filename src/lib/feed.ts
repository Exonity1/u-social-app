// Reine UI-Logik für Story 5 (Chronologischer Feed: Trennlinie und Verblassen).
// Spezifikation: docs/specs/05-feed.md

export const FEED_DIVIDER_LABEL = 'Neu seit deinem letzten Besuch';
export const FEED_CAUGHT_UP_LABEL = 'Du bist auf dem neuesten Stand';
export const FEED_FADE_WINDOW_MINUTES = 60;
export const FEED_MIN_OPACITY = 0.4;

const FADE_WINDOW_MS = FEED_FADE_WINDOW_MINUTES * 60_000;

export type FeedPostMeta = {
  authorId: string;
  createdAt: string;
};

// Index des untersten neuen Posts (in einer neueste-zuerst sortierten Liste),
// unter dem die Trennlinie erscheint; null, wenn keine Trennlinie gezeigt wird.
// Neu = fremder Post mit created_at echt nach dem letzten Besuch; eigene Posts nie.
export function findNewDividerAfterIndex(
  posts: readonly FeedPostMeta[],
  currentUserId: string,
  lastSeenAt: string | null,
): number | null {
  if (lastSeenAt === null) return null;
  const seen = new Date(lastSeenAt).getTime();

  let lowestNew = -1;
  posts.forEach((post, index) => {
    if (post.authorId !== currentUserId && new Date(post.createdAt).getTime() > seen) lowestNew = index;
  });

  // Kein neuer Post, oder darunter folgt nichts mehr: keine Trennlinie.
  if (lowestNew < 0 || lowestNew === posts.length - 1) return null;
  return lowestNew;
}

// Deckkraft eines Posts: 1 ab 60 Min. Restzeit, in der letzten Stunde linear bis 0,4.
export function calculatePostOpacity(expiresAt: string, now: Date): number {
  const remaining = new Date(expiresAt).getTime() - now.getTime();
  if (remaining >= FADE_WINDOW_MS) return 1;
  if (remaining <= 0) return FEED_MIN_OPACITY;
  return FEED_MIN_OPACITY + (1 - FEED_MIN_OPACITY) * (remaining / FADE_WINDOW_MS);
}
