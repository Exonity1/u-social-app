// Reine UI-Logik für Story 5 (Chronologischer Feed: Trennlinie und Verblassen).
// Spezifikation: docs/specs/05-feed.md

export const FEED_DIVIDER_LABEL = 'Neu seit deinem letzten Besuch';
export const FEED_CAUGHT_UP_LABEL = 'Du bist auf dem neuesten Stand';
export const FEED_FADE_WINDOW_MINUTES = 60;
export const FEED_MIN_OPACITY = 0.4;

export type FeedPostMeta = {
  authorId: string;
  createdAt: string;
};

// Index des untersten neuen Posts (in einer neueste-zuerst sortierten Liste),
// unter dem die Trennlinie erscheint; null, wenn keine Trennlinie gezeigt wird.
export function findNewDividerAfterIndex(
  _posts: readonly FeedPostMeta[],
  _currentUserId: string,
  _lastSeenAt: string | null,
): number | null {
  throw new Error('Not implemented');
}

// Deckkraft eines Posts: 1 ab 60 Min. Restzeit, in der letzten Stunde linear bis 0,4.
export function calculatePostOpacity(_expiresAt: string, _now: Date): number {
  throw new Error('Not implemented');
}
