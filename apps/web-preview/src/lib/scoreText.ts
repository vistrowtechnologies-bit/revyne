// Google Score task text comes from the server in English (backend _shared/google_score.ts). The task key is
// stable, so in Hindi the known label and tip texts are swapped for translations. Anything that does not match
// exactly (a changed server wording, an unknown key) is shown as the server sent it. English never goes through here.
import { getLang, t } from '../i18n';
import type { ScoreItem } from './api';

const TIPS: Record<string, string> = {
  'Ask every customer to share their experience — steady new reviews lift your average.': 'score.tip.rating',
  'Aim for 100+ reviews. Share your QR poster and WhatsApp link after every visit.': 'score.tip.reviews',
  'Reply to reviews as they come in — Google shows customers you care.': 'score.tip.repliesFirst',
  'Reply to every review, good or bad.': 'score.tip.replies',
  'Add a description of what you do, so customers and Google understand your business.': 'score.tip.description',
  'Add at least 10 clear photos of your shop, work and team.': 'score.tip.photos',
  'Add your opening hours so customers know when to visit.': 'score.tip.hours',
  'Post an update or offer every week to stay fresh on Google.': 'score.tip.posts',
  'Add a phone number customers can call.': 'score.tip.phone',
  'Add a website or social media page link.': 'score.tip.website',
  'Add other categories that describe your services in your Google profile.': 'score.tip.categories',
};
const LABELS: Record<string, string> = {
  Rating: 'score.label.rating',
  'Replies to reviews': 'score.label.replies',
  'Business description': 'score.label.description',
  Photos: 'score.label.photos',
  'Opening hours': 'score.label.hours',
  'Recent posts': 'score.label.posts',
  'Phone number': 'score.label.phone',
  Website: 'score.label.website',
  'Extra categories': 'score.label.categories',
};

export function scoreLabel(i: ScoreItem): string {
  if (getLang() !== 'hi') return i.label;
  const fixed = LABELS[i.label];
  if (fixed) return t(fixed);
  // The only labels with a number in them, in the exact shape the server writes them.
  let m = /^Rating \((\d+(?:\.\d)?)★\)$/.exec(i.label);
  if (m && i.key === 'rating') return t('score.label.ratingValue', { n: m[1] });
  m = /^Number of reviews \((\d+)\)$/.exec(i.label);
  if (m && i.key === 'reviews') return t('score.label.reviewsCount', { n: m[1] });
  m = /^Photos \((\d+)\)$/.exec(i.label);
  if (m && i.key === 'photos') return t('score.label.photosCount', { n: m[1] });
  return i.label;
}

export function scoreTip(i: ScoreItem): string | null | undefined {
  if (getLang() !== 'hi' || !i.tip) return i.tip;
  const k = TIPS[i.tip];
  return k ? t(k) : i.tip;
}
