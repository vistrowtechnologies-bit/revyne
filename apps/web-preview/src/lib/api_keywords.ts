// Client for the gbp-keywords edge function (keyword advice). Kept out of
// lib/api.ts on purpose; it only reuses invoke() and BlockedError.
import { invoke } from './supabase';
import { BlockedError } from './api';

export type KeywordGap = {
  keyword: string;
  /** Exact count Google reported, or null when Google only gave a "fewer than N" label. */
  count: number | null;
  below: number | null;
  inDescription: boolean;
  inPosts: boolean;
  partialDescription: boolean;
  partialPosts: boolean;
  missing: 'both' | 'description' | 'posts' | 'none';
  reason: string;
};

export type KeywordAdviceData = {
  gaps: KeywordGap[];
  covered: KeywordGap[];
  skippedBrand: string[];
  descriptionEmpty: boolean;
  /** null when Google's posts could not be read. */
  postsChecked: number | null;
  keywordsSeen: number;
};

const RECONNECT = 'Google access expired. Please connect your Google profile again.';

/** Same status handling as the other gbp-* calls (see check() in lib/api.ts). */
export async function keywordGaps(): Promise<KeywordAdviceData> {
  const data = await invoke('gbp-keywords', { action: 'gaps' });
  switch (data.status) {
    case 'ok':
      return {
        gaps: data.gaps ?? [],
        covered: data.covered ?? [],
        skippedBrand: data.skippedBrand ?? [],
        descriptionEmpty: !!data.descriptionEmpty,
        postsChecked: data.postsChecked ?? null,
        keywordsSeen: Number(data.keywordsSeen ?? 0),
      };
    case 'not_linked':
      throw new BlockedError('Link your Google Business Profile first.', 'not_linked');
    case 'reconnect':
      throw new BlockedError(RECONNECT, 'reconnect');
    case 'api_not_approved':
      throw new BlockedError('Google has not switched on this feature for RevYne yet.', 'api_not_approved');
    default:
      throw new BlockedError(data.message ?? 'Something went wrong. Please try again.');
  }
}
