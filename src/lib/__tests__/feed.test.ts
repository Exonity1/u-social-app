// Jest-Tests für Story 5: Chronologischer Feed (Trennlinie und Verblassen).
// Quelle: docs/specs/05-feed.md
import { describe, expect, it } from '@jest/globals';

import {
  calculatePostOpacity,
  FEED_CAUGHT_UP_LABEL,
  FEED_DIVIDER_LABEL,
  FEED_FADE_WINDOW_MINUTES,
  FEED_MIN_OPACITY,
  findNewDividerAfterIndex,
  type FeedPostMeta,
} from '@/lib/feed';

const ME = 'user-me';
const FRIEND = 'user-friend';
const LAST_SEEN = '2026-12-06T12:00:00.000Z';

describe('Feed-Konstanten', () => {
  it('entsprechen der Spezifikation (docs/specs/05-feed.md)', () => {
    expect(FEED_DIVIDER_LABEL).toBe('Neu seit deinem letzten Besuch');
    expect(FEED_CAUGHT_UP_LABEL).toBe('Du bist auf dem neuesten Stand');
    expect(FEED_FADE_WINDOW_MINUTES).toBe(60);
    expect(FEED_MIN_OPACITY).toBe(0.4);
  });
});

describe('findNewDividerAfterIndex (AK 6)', () => {
  it('setzt die Trennlinie nach dem Beispiel aus der Spec (eigener Post über und unter der Linie)', () => {
    const posts: FeedPostMeta[] = [
      { authorId: ME, createdAt: '2026-12-06T12:10:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
      { authorId: ME, createdAt: '2026-12-06T12:02:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T11:50:00.000Z' },
    ];
    // Unterster neuer Post ist der fremde Post bei Index 1 (12:05) -> Linie zwischen 12:05 und 12:02.
    expect(findNewDividerAfterIndex(posts, ME, LAST_SEEN)).toBe(1);
  });

  it('setzt die Trennlinie auch dann, wenn unter dem untersten neuen Post nur ein eigener Post folgt', () => {
    const posts: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
      { authorId: ME, createdAt: '2026-12-06T12:02:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(posts, ME, LAST_SEEN)).toBe(0);
  });

  it('setzt die Trennlinie unter den untersten von mehreren neuen Posts', () => {
    const posts: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: '2026-12-06T12:15:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T11:59:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(posts, ME, LAST_SEEN)).toBe(1);
  });

  it('wertet created_at === lastSeenAt als nicht neu (streng größer)', () => {
    const posts: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
      { authorId: FRIEND, createdAt: LAST_SEEN },
    ];
    // Index 1 ist exakt zum letzten Besuch -> nicht neu -> Linie nach Index 0.
    expect(findNewDividerAfterIndex(posts, ME, LAST_SEEN)).toBe(0);

    const onlyExact: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: LAST_SEEN },
      { authorId: FRIEND, createdAt: '2026-12-06T11:00:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(onlyExact, ME, LAST_SEEN)).toBeNull();
  });

  it('zeigt keine Trennlinie beim ersten Besuch (lastSeenAt = null)', () => {
    const posts: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T11:00:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(posts, ME, null)).toBeNull();
  });

  it('zeigt keine Trennlinie, wenn alle Posts neu sind (unterster neuer Post steht ganz unten)', () => {
    const posts: FeedPostMeta[] = [
      { authorId: ME, createdAt: '2026-12-06T12:10:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T12:05:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(posts, ME, LAST_SEEN)).toBeNull();
  });

  it('zeigt keine Trennlinie, wenn kein Post neu ist (nur ältere oder nur eigene Posts)', () => {
    const onlyOlder: FeedPostMeta[] = [
      { authorId: FRIEND, createdAt: '2026-12-06T11:50:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T10:00:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(onlyOlder, ME, LAST_SEEN)).toBeNull();

    const onlyOwnNew: FeedPostMeta[] = [
      { authorId: ME, createdAt: '2026-12-06T12:10:00.000Z' },
      { authorId: FRIEND, createdAt: '2026-12-06T11:00:00.000Z' },
    ];
    expect(findNewDividerAfterIndex(onlyOwnNew, ME, LAST_SEEN)).toBeNull();
  });

  it('zeigt keine Trennlinie bei leerem Feed', () => {
    expect(findNewDividerAfterIndex([], ME, LAST_SEEN)).toBeNull();
  });
});

describe('calculatePostOpacity (AK 7)', () => {
  const now = new Date('2026-12-06T12:00:00.000Z');
  const expiresInMinutes = (minutes: number) => new Date(now.getTime() + minutes * 60_000).toISOString();

  it.each([
    [120, 1],
    [61, 1],
    [60, 1],
    [30, 0.7],
    [15, 0.55],
    [0, 0.4],
    [-10, 0.4],
  ])('liefert bei %s Min. Restzeit die Deckkraft %s', (minutes, expected) => {
    expect(calculatePostOpacity(expiresInMinutes(minutes), now)).toBeCloseTo(expected, 5);
  });
});
