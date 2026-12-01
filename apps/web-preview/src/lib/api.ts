// Mirrors the Dart repositories in apps/mobile/lib/features/*: same tables,
// selects, RLS-backed writes and edge-function actions/status handling.
import { invoke, supabase } from './supabase';
import { normalizeSettings, toStored, type ReplySettings } from './replySettings';
import { t } from '../i18n';

// ── Business (business_repository.dart) ────────────────────────────────────
export type Business = {
  id: string;
  ownerId: string;
  name: string;
  publicSlug: string;
  category?: string | null;
  city?: string | null;
  address?: string | null;
  phone?: string | null;
  googleReviewUrl?: string | null;
  gbpLocation?: string | null;
  verifiedAt?: string | null;
  products: string[];
  reviewLanguages: string[];
  replyTone: string;
  replySettings: ReplySettings; // per-rating AI reply length and language
  weeklyTargets: Record<string, unknown>; // {} until the owner sets them; shared by phone and web
  festivalReligions: string[]; // [] until the owner picks; hindu | muslim | christian | sikh | jain | buddhist
  postingTime: string | null; // none | morning | afternoon | evening; null until set
  isVerified: boolean;
};

export function toBusiness(j: any): Business {
  return {
    id: j.id,
    ownerId: j.owner_id,
    name: j.name,
    publicSlug: j.public_slug,
    category: j.category,
    city: j.city,
    address: j.address,
    phone: j.phone,
    googleReviewUrl: j.google_review_url,
    gbpLocation: j.gbp_location,
    verifiedAt: j.verified_at,
    products: j.products ?? [],
    reviewLanguages: j.review_languages ?? ['en'],
    replyTone: j.reply_tone ?? 'friendly',
    replySettings: normalizeSettings(j.reply_settings),
    weeklyTargets: j.weekly_targets && typeof j.weekly_targets === 'object' ? j.weekly_targets : {},
    festivalReligions: Array.isArray(j.festival_religions) ? j.festival_religions : [],
    postingTime: j.posting_time ?? null,
    isVerified: j.verified_at != null,
  };
}

export async function fetchMyBusiness(): Promise<Business | null> {
  const { data: u } = await supabase.auth.getUser();
  const userId = u.user?.id;
  if (!userId) return null;
  const { data, error } = await supabase.from('businesses').select().eq('owner_id', userId).order('created_at').limit(1).maybeSingle();
  if (error) throw error;
  return data ? toBusiness(data) : null;
}

export async function updatePreferences(id: string, p: { products: string[]; reviewLanguages: string[]; replyTone: string }) {
  const { data, error } = await supabase
    .from('businesses')
    .update({ products: p.products, review_languages: p.reviewLanguages, reply_tone: p.replyTone })
    .eq('id', id)
    .select()
    .single();
  if (error) throw error;
  return toBusiness(data);
}

/** Weekly to-do targets and posting time, stored on the account (columns weekly_targets, posting_time). */
export async function updateRhythm(id: string, p: { weeklyTargets?: Record<string, number>; postingTime?: string }) {
  const row: Record<string, unknown> = {};
  if (p.weeklyTargets) row.weekly_targets = p.weeklyTargets;
  if (p.postingTime) row.posting_time = p.postingTime;
  const { error } = await supabase.from('businesses').update(row).eq('id', id);
  if (error) throw error;
}

/** Festival greeting religions (column festival_religions; the update errors until the migration is applied, callers ignore that). */
export async function updateFestivalReligions(id: string, r: string[]) {
  const { error } = await supabase.from('businesses').update({ festival_religions: r }).eq('id', id);
  if (error) throw error;
}

/** Per-rating reply settings (owner-editable column, validated by the database). */
export async function updateReplySettings(id: string, s: ReplySettings) {
  const { data, error } = await supabase.from('businesses').update({ reply_settings: toStored(s) }).eq('id', id).select().single();
  if (error) throw error;
  return toBusiness(data);
}

// ── Dashboard (dashboard.dart) ─────────────────────────────────────────────
export type DashboardStats = {
  visits7d: number;
  visitsPrev7d: number;
  google7d: number;
  googlePrev7d: number;
  avgRating30d: number | null;
  visitsTotal: number;
  unreadFeedback: number;
  daily: { day: Date; visits: number; google: number }[];
};

export async function dashboardStats(businessId: string): Promise<DashboardStats> {
  const { data, error } = await supabase.rpc('get_dashboard_stats', { p_business_id: businessId });
  if (error) throw error;
  const j = (data ?? {}) as Record<string, any>;
  const i = (k: string) => Number(j[k] ?? 0);
  return {
    visits7d: i('visits_7d'),
    visitsPrev7d: i('visits_prev_7d'),
    google7d: i('google_7d'),
    googlePrev7d: i('google_prev_7d'),
    avgRating30d: j.avg_rating_30d == null ? null : Number(j.avg_rating_30d),
    visitsTotal: i('visits_total'),
    unreadFeedback: i('unread_feedback'),
    daily: ((j.daily_7d as any[]) ?? []).map((d) => ({ day: new Date(`${d.day}T00:00:00`), visits: Number(d.visits ?? 0), google: Number(d.google ?? 0) })),
  };
}

export function weekDelta(cur: number, prev: number) {
  if (cur === prev) return t('common.sameAsLastWeek');
  if (prev === 0) return t('common.newThisWeek');
  const d = cur - prev;
  return t('common.vsLastWeek', { d: `${d > 0 ? '+' : '−'}${Math.abs(d)}` });
}

// ── Private feedback + visits (reviews_repository.dart) ────────────────────
export type Feedback = { id: string; message: string; createdAt: Date; rating?: number | null; contactName?: string | null; contact?: string | null; readAt?: string | null; unread: boolean };
export type Visit = { id: string; createdAt: Date; rating?: number | null; highlights: string[]; text?: string | null; copied: boolean; openedGoogle: boolean };

export async function feedback(businessId: string): Promise<Feedback[]> {
  const { data, error } = await supabase
    .from('private_feedback')
    .select('id,message,created_at,rating,contact_name,contact,read_at')
    .eq('business_id', businessId)
    .order('created_at', { ascending: false })
    .limit(100);
  if (error) throw error;
  return (data ?? []).map((j: any) => ({
    id: j.id,
    message: j.message,
    createdAt: new Date(j.created_at),
    rating: j.rating,
    contactName: j.contact_name,
    contact: j.contact,
    readAt: j.read_at,
    unread: j.read_at == null,
  }));
}

export async function visits(businessId: string): Promise<Visit[]> {
  const { data, error } = await supabase
    .from('review_sessions')
    .select('id,created_at,rating,highlights,language,draft,copied_at,opened_google_at')
    .eq('business_id', businessId)
    .order('created_at', { ascending: false })
    .limit(100);
  if (error) throw error;
  return (data ?? []).map((j: any) => ({
    id: j.id,
    createdAt: new Date(j.created_at),
    rating: j.rating,
    highlights: j.highlights ?? [],
    text: j.draft,
    copied: j.copied_at != null,
    openedGoogle: j.opened_google_at != null,
  }));
}

export async function deleteFeedback(id: string) {
  const { error } = await supabase.from('private_feedback').delete().eq('id', id);
  if (error) throw error;
}

export async function markFeedbackRead(id: string) {
  const { error } = await supabase.from('private_feedback').update({ read_at: new Date().toISOString() }).eq('id', id);
  if (error) throw error;
}

// ── Shared status handling for the gbp-* functions ─────────────────────────
export type Block = 'not_linked' | 'reconnect' | 'api_not_approved';
export class BlockedError extends Error {
  constructor(message: string, readonly block?: Block) {
    super(message);
  }
}

function check(data: Record<string, any>, messages: { not_linked: string; reconnect: string; api_not_approved: string }) {
  switch (data.status) {
    case 'ok':
      return data;
    case 'not_linked':
      throw new BlockedError(messages.not_linked, 'not_linked');
    case 'reconnect':
      throw new BlockedError(messages.reconnect, 'reconnect');
    case 'api_not_approved':
      throw new BlockedError(messages.api_not_approved, 'api_not_approved');
    default:
      throw new BlockedError(data.message ?? 'Something went wrong. Please try again.');
  }
}

const RECONNECT = 'Google access expired. Please connect your Google profile again.';
const LINK_FIRST = 'Link your Google Business Profile first.';

// ── Google reviews (google_reviews_repository.dart) ────────────────────────
export type GoogleReview = { id: string; reviewer?: string | null; photoUrl?: string | null; rating: number; comment: string; createdAt: Date; reply?: string | null; needsReply: boolean; displayComment: string };
export type ReviewsPage = { reviews: GoogleReview[]; averageRating: number | null; totalCount: number; nextPageToken?: string | null };

function toReview(j: any): GoogleReview {
  const comment: string = j.comment ?? '';
  const m = /^\(Translated by Google\)\s*([\s\S]*?)\s*\(Original\)/.exec(comment);
  const reply = j.reply?.comment ?? null;
  return {
    id: j.id,
    reviewer: j.reviewer,
    photoUrl: j.photoUrl,
    rating: Number(j.rating ?? 0),
    comment,
    createdAt: new Date(j.createdAt),
    reply,
    needsReply: !reply,
    displayComment: (m?.[1] ?? comment).trim(),
  };
}

async function reviewsCall(body: Record<string, unknown>) {
  const data = await invoke('gbp-reviews', body);
  if (data.status === 'api_not_approved') {
    throw new BlockedError(
      data.reason === 'service_disabled' ? "RevYne's reviews access is being switched on. Please check back soon." : 'Google has not switched on reviews access for RevYne yet.',
      'api_not_approved',
    );
  }
  return check(data, { not_linked: 'Link your Google Business Profile to see reviews.', reconnect: RECONNECT, api_not_approved: '' });
}

export async function listReviews(pageToken?: string | null): Promise<ReviewsPage> {
  const j = await reviewsCall({ action: 'list', ...(pageToken ? { pageToken } : {}) });
  return {
    reviews: ((j.reviews as any[]) ?? []).map(toReview),
    averageRating: j.averageRating == null ? null : Number(j.averageRating),
    totalCount: Number(j.totalReviewCount ?? 0),
    nextPageToken: j.nextPageToken,
  };
}
export const draftReply = async (reviewId: string) => (await reviewsCall({ action: 'draft', reviewId })).draft as string;
export const postReply = (reviewId: string, comment: string) => reviewsCall({ action: 'reply', reviewId, comment });
export const deleteReply = (reviewId: string) => reviewsCall({ action: 'unreply', reviewId });

// ── Google profile + score (profile_repository.dart) ───────────────────────
export type DayHours = { day: string; open: string; close: string };
export type SpecialDay = { date: string; closed: boolean; open?: string; close?: string };
export type GbpProfile = {
  title: string;
  description: string;
  phone: string;
  website: string;
  hours: DayHours[];
  specialHours: SpecialDay[];
  primaryCategory?: string | null;
  additionalCategories: string[];
  splitHours: boolean;
  hasPendingEdits: boolean;
  googleUpdated: boolean;
  mapsUri?: string | null;
};
export type ScoreAction = 'description' | 'hours' | 'phone' | 'website' | 'get_reviews' | 'reply' | 'photos' | 'posts' | 'none';
export type ScoreItem = { key: string; label: string; earned: number; max: number; tip?: string | null; action: ScoreAction };
export type ProfileView = { profile: GbpProfile; score: number; items: ScoreItem[]; tasks: ScoreItem[] };

function toProfileView(j: any): ProfileView {
  const p = j.profile ?? {};
  const items: ScoreItem[] = (j.score?.items ?? []).map((i: any) => ({
    key: i.key,
    label: i.label,
    earned: Number(i.earned),
    max: Number(i.max),
    tip: i.tip,
    action: (['description', 'hours', 'phone', 'website', 'get_reviews', 'reply', 'photos', 'posts'].includes(i.action) ? i.action : 'none') as ScoreAction,
  }));
  return {
    profile: {
      title: p.title ?? '',
      description: p.description ?? '',
      phone: p.phone ?? '',
      website: p.website ?? '',
      hours: p.hours ?? [],
      specialHours: p.specialHours ?? [],
      primaryCategory: p.primaryCategory,
      additionalCategories: p.additionalCategories ?? [],
      splitHours: !!p.splitHours,
      hasPendingEdits: !!p.hasPendingEdits,
      googleUpdated: !!p.googleUpdated,
      mapsUri: p.mapsUri,
    },
    score: Number(j.score?.score ?? 0),
    items,
    tasks: items.filter((i) => i.earned < i.max).sort((a, b) => b.max - b.earned - (a.max - a.earned)),
  };
}

async function profileCall(body: Record<string, unknown>) {
  return check(await invoke('gbp-profile', body), { not_linked: LINK_FIRST, reconnect: RECONNECT, api_not_approved: 'Google has not switched on profile access for RevYne yet.' });
}
export const getProfile = async () => toProfileView(await profileCall({ action: 'get' }));
export const updateProfile = async (field: string, value: unknown) => toProfileView(await profileCall({ action: 'update', field, value }));
export const draftDescription = async () => (await profileCall({ action: 'draft_description' })).draft as string;

/** Details Google changed itself (e.g. from public suggestions): yours vs Google's version. */
export type GoogleChange = { field: string; label: string; editable: boolean; mine: string; google: string; mineValue?: unknown; googleValue?: unknown };
export async function googleChanges(): Promise<{ changes: GoogleChange[]; mapsUri?: string | null }> {
  const j = await profileCall({ action: 'google_changes' });
  return { changes: (j.changes as GoogleChange[]) ?? [], mapsUri: j.mapsUri };
}

// ── Posts + photos (content_repository.dart) ───────────────────────────────
export const POST_TYPES = [
  { api: 'STANDARD', label: 'Update' },
  { api: 'OFFER', label: 'Offer' },
  { api: 'EVENT', label: 'Event' },
] as const;
export type PostTypeApi = (typeof POST_TYPES)[number]['api'];
export const postTypeLabel = (api?: string) => t(`posts.type.${POST_TYPES.find((p) => p.api === api)?.api ?? 'STANDARD'}`);

export const POST_BUTTONS = [
  { api: 'NONE', label: 'No button', needsLink: false },
  { api: 'CALL', label: 'Call now', needsLink: false },
  { api: 'LEARN_MORE', label: 'Learn more', needsLink: true },
  { api: 'ORDER', label: 'Order online', needsLink: true },
  { api: 'BOOK', label: 'Book', needsLink: true },
  { api: 'SHOP', label: 'Shop', needsLink: true },
] as const;

export const PHOTO_CATEGORIES = [
  { api: 'EXTERIOR', label: 'Outside' },
  { api: 'INTERIOR', label: 'Inside' },
  { api: 'PRODUCT', label: 'Products' },
  { api: 'AT_WORK', label: 'At work' },
  { api: 'TEAMS', label: 'Team' },
  { api: 'COVER', label: 'Cover photo' },
  { api: 'LOGO', label: 'Logo' },
] as const;

export type GbpPost = { name: string; type: string; summary: string; title?: string | null; state: string; createdAt: Date; photoUrl?: string | null; searchUrl?: string | null };
export type ScheduledPost = { id: string; type: string; summary: string; title?: string | null; publishAt: Date; status: string; error?: string | null; mediaPath?: string | null };
export type GbpPhoto = { name: string; url: string; thumbnailUrl?: string | null; category?: string | null };

export type PostForm = {
  type: PostTypeApi;
  summary: string;
  title: string;
  startDate: string; // YYYY-MM-DD or ''
  endDate: string;
  couponCode: string;
  terms: string;
  button: string;
  buttonUrl: string;
};

export function postFormJson(f: PostForm) {
  const btn = POST_BUTTONS.find((b) => b.api === f.button)!;
  return {
    type: f.type,
    summary: f.summary.trim(),
    ...(f.type !== 'STANDARD' ? { title: f.title.trim(), startDate: f.startDate, endDate: f.endDate } : {}),
    ...(f.type === 'OFFER' ? { couponCode: f.couponCode.trim(), terms: f.terms.trim() } : {}),
    ...(f.type !== 'OFFER' ? { button: f.button, ...(btn.needsLink ? { buttonUrl: f.buttonUrl.trim() } : {}) } : {}),
  };
}

async function contentCall(body: Record<string, unknown>) {
  return check(await invoke('gbp-content', body), { not_linked: LINK_FIRST, reconnect: RECONNECT, api_not_approved: 'Google has not switched on this feature for RevYne yet.' });
}

// ── Weekly post suggestion (gbp-suggestions) ──────────────────────────────
export type Suggestion = { id: string; weekStart: string; topic: string; kind: string /* festival-linked or evergreen; plain string so the icon check ignores it */; festival?: string | null; summary: string; imageHint: string; status: 'new' | 'dismissed' | 'used' };

/** Like contentCall, but 'limit' (weekly "another idea" cap) is passed back instead of thrown. */
async function suggestionsCall(body: Record<string, unknown>): Promise<{ status: 'ok' | 'limit'; message?: string; suggestion?: Suggestion | null; suggestions?: Suggestion[] }> {
  // invoke() throws the server's own message (503: AI unavailable, 401: sign in again, 502: something went wrong); only a call that never got an answer uses this fallback.
  const data = await invoke('gbp-suggestions', body, "Couldn't reach RevYne. Check your connection and try again.");
  if (data.status === 'limit') return { status: 'limit', message: data.message };
  return check(data, { not_linked: LINK_FIRST, reconnect: RECONNECT, api_not_approved: 'Google has not switched on this feature for RevYne yet.' }) as { status: 'ok'; suggestion?: Suggestion | null };
}

/** This week's idea, or null when there is none, or it was dismissed or already used. */
export async function currentSuggestion(): Promise<Suggestion | null> {
  const r = await suggestionsCall({ action: 'current' });
  if (r.status === 'limit') throw new Error(r.message ?? 'No suggestion available right now. Please check back tomorrow.');
  const s = r.suggestion ?? null;
  return s && s.status === 'new' ? s : null;
}
/** A fresh idea; `limit` is true when this week's allowance is used up. */
export async function anotherSuggestion(id: string): Promise<{ suggestion: Suggestion | null; limit?: string }> {
  const r = await suggestionsCall({ action: 'another', id });
  return r.status === 'limit' ? { suggestion: null, limit: r.message ?? 'You have used this week\'s ideas. A new one arrives next week.' } : { suggestion: r.suggestion && r.suggestion.status === 'new' ? r.suggestion : null };
}
export const dismissSuggestion = (id: string) => suggestionsCall({ action: 'dismiss', id });
/** The last 20 ideas with their outcome: new = pending, used = approved, dismissed = rejected. */
export async function suggestionHistory(): Promise<Suggestion[]> {
  const r = await suggestionsCall({ action: 'list' });
  if (r.status === 'limit') throw new Error(r.message ?? "Couldn't load your ideas.");
  return r.suggestions ?? [];
}
export const markSuggestionUsed = (id: string) => suggestionsCall({ action: 'used', id });

export async function listPosts(): Promise<GbpPost[]> {
  const j = await contentCall({ action: 'posts' });
  return ((j.posts as any[]) ?? []).map((p) => ({ ...p, state: p.state ?? 'PROCESSING', summary: p.summary ?? '', createdAt: new Date(p.createdAt) }));
}
export const draftPost = async (type: string, brief: string, title?: string) =>
  (await contentCall({ action: 'post_draft', type, brief, ...(title ? { title } : {}) })).draft as string;
export const createPost = (form: PostForm, mediaPath?: string) => contentCall({ action: 'post_create', post: postFormJson(form), ...(mediaPath ? { mediaPath } : {}) });
export const deletePost = (name: string) => contentCall({ action: 'post_delete', name });
export const schedulePost = (form: PostForm, publishAt: Date, mediaPath?: string) =>
  contentCall({ action: 'post_schedule', post: postFormJson(form), publishAt: publishAt.toISOString(), ...(mediaPath ? { mediaPath } : {}) });
export const cancelScheduled = (id: string) => contentCall({ action: 'schedule_cancel', id });
/** A failed scheduled post goes back to pending and is published again by the scheduler (within about 5 minutes). */
export const retryScheduled = (id: string) => contentCall({ action: 'schedule_retry', id });

export async function scheduledPosts(businessId: string): Promise<ScheduledPost[]> {
  const weekAgo = new Date(Date.now() - 7 * 864e5).toISOString();
  const { data, error } = await supabase
    .from('scheduled_posts')
    .select('id,post,publish_at,status,error,media_path')
    .eq('business_id', businessId)
    .or(`status.in.(pending,publishing),and(status.eq.failed,publish_at.gte.${weekAgo})`)
    .order('publish_at');
  if (error) throw error;
  return (data ?? []).map((j: any) => ({
    id: j.id,
    type: j.post?.type,
    summary: j.post?.summary ?? '',
    title: j.post?.title || null,
    publishAt: new Date(j.publish_at),
    status: j.status,
    error: j.error,
    mediaPath: j.media_path ?? null,
  }));
}

/** A short-lived link to an image RevYne holds for a scheduled post (private bucket). Null when it cannot be read. */
export async function signedMediaLink(path: string): Promise<string | null> {
  const { data, error } = await supabase.storage.from('gbp-media').createSignedUrl(path, 3600);
  return error ? null : data.signedUrl;
}

export type PhotoPage = { photos: GbpPhoto[]; total: number; nextPageToken: string | null };
/** One page of photos (24). Photos deleted through RevYne are already left out. */
export async function listPhotos(pageToken?: string): Promise<PhotoPage> {
  const j = await contentCall({ action: 'photos', ...(pageToken ? { pageToken } : {}) });
  return { photos: j.photos ?? [], total: Number(j.total ?? 0), nextPageToken: (j.nextPageToken as string | null) ?? null };
}
export const addPhoto = (mediaPath: string, category: string) => contentCall({ action: 'photo_add', mediaPath, category });
export const deletePhoto = (name: string) => contentCall({ action: 'photo_delete', name });

const randomId = (n: number) => Array.from(crypto.getRandomValues(new Uint8Array(n)), (b) => 'abcdefghijklmnopqrstuvwxyz0123456789'[b % 36]).join('');

/** Uploads a picked photo to the private bucket; returns its path for Google. */
export async function uploadMedia(businessId: string, blob: Blob, png: boolean) {
  const path = `${businessId}/${randomId(20)}.${png ? 'png' : 'jpg'}`;
  const { error } = await supabase.storage.from('gbp-media').upload(path, blob, { contentType: png ? 'image/png' : 'image/jpeg' });
  if (error) {
    const status = (error as any).statusCode ?? (error as any).status;
    throw new Error(String(status) === '413' ? 'That photo is too large (5 MB max).' : 'Could not upload the photo. Please try again.');
  }
  return path;
}

// ── Insights + report (insights_repository.dart, report_repository.dart) ───
export type Totals = { searchViews: number; mapsViews: number; calls: number; directions: number; websiteClicks: number; chats: number; views: number; actions: number };
export type Keyword = { keyword: string; label: string };
export type Insights = { days: number; start: Date; end: Date; totals: Totals; previous: Totals; daily: { date: Date; views: number; actions: number }[]; keywords: Keyword[] };

function toTotals(j: any): Totals {
  const n = (k: string) => Number(j?.[k] ?? 0);
  const t = { searchViews: n('searchViews'), mapsViews: n('mapsViews'), calls: n('calls'), directions: n('directions'), websiteClicks: n('websiteClicks'), chats: n('chats') };
  return { ...t, views: t.searchViews + t.mapsViews, actions: t.calls + t.directions + t.websiteClicks + t.chats };
}
const toKeyword = (k: any): Keyword => ({ keyword: k.keyword, label: k.count != null ? `${k.count}` : k.below != null ? `< ${k.below}` : '–' });
const day = (s: string) => new Date(`${s.slice(0, 10)}T00:00:00`);
export const isoDate = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

export async function insights(range: { days: number; start?: Date; end?: Date }): Promise<Insights> {
  const body = range.start && range.end ? { action: 'get', start: isoDate(range.start), end: isoDate(range.end) } : { action: 'get', days: range.days };
  const j = check(await invoke('gbp-insights', body), { not_linked: LINK_FIRST, reconnect: RECONNECT, api_not_approved: 'Google has not switched on stats for RevYne yet.' });
  return {
    days: Number(j.range.days),
    start: day(j.range.start),
    end: day(j.range.end),
    totals: toTotals(j.totals),
    previous: toTotals(j.previous),
    daily: (j.daily as any[]).map((d) => ({ date: day(d.date), views: Number(d.views), actions: Number(d.actions) })),
    keywords: ((j.keywords as any[]) ?? []).map(toKeyword),
  };
}

export function percentChange(now: number, before?: number | null): number | null {
  if (!before) return null;
  return Math.round(((now - before) / before) * 100);
}

export type MonthlyReport = {
  month: Date;
  businessName: string;
  city?: string | null;
  complete: boolean;
  statsThrough?: Date | null;
  google?: Totals | null;
  previousGoogle?: Totals | null;
  reviews?: { received: number; replied: number; averageRating?: number | null } | null;
  ratingAverage?: number | null;
  ratingTotal?: number | null;
  postsPublished?: number | null;
  offers: number;
  events: number;
  searches: Keyword[];
  pageVisits?: number | null;
  wentToGoogle?: number | null;
  privateMessages?: number | null;
};

export async function monthlyReport(month: Date): Promise<MonthlyReport> {
  const key = `${month.getFullYear()}-${String(month.getMonth() + 1).padStart(2, '0')}`;
  const j = await invoke('gbp-report', { action: 'get', month: key }, 'Could not load the report. Please try again.');
  if (j.status !== 'ok') throw new Error(j.message ?? 'Could not load the report.');
  return {
    month: new Date(month.getFullYear(), month.getMonth(), 1),
    businessName: j.business?.name ?? '',
    city: j.business?.city,
    complete: j.complete ?? true,
    statsThrough: j.statsThrough ? day(j.statsThrough) : null,
    google: j.google ? toTotals(j.google) : null,
    previousGoogle: j.previousGoogle ? toTotals(j.previousGoogle) : null,
    reviews: j.reviews ? { received: Number(j.reviews.received), replied: Number(j.reviews.replied), averageRating: j.reviews.averageRating } : null,
    ratingAverage: j.rating?.average,
    ratingTotal: j.rating?.total,
    postsPublished: j.posts?.published,
    offers: Number(j.posts?.offers ?? 0),
    events: Number(j.posts?.events ?? 0),
    searches: ((j.searches as any[]) ?? []).map(toKeyword),
    pageVisits: j.revyne?.pageVisits,
    wentToGoogle: j.revyne?.wentToGoogle,
    privateMessages: j.revyne?.privateMessages,
  };
}

// ── Google connect (gbp_repository.dart) ───────────────────────────────────
export type ConnectStatus = 'ok' | 'api_not_approved' | 'missing_scope' | 'no_refresh_token' | 'reconnect' | 'already_has_business' | 'location_taken' | 'not_found';
export type LocationOption = { account: string; location: string; title: string; city?: string | null; takenByOther: boolean };
export type ConnectResult = { status: ConnectStatus; locations: LocationOption[]; business?: Business | null };

const STATUSES: ConnectStatus[] = ['ok', 'api_not_approved', 'missing_scope', 'no_refresh_token', 'already_has_business', 'location_taken', 'not_found'];
async function connectCall(body: Record<string, unknown>): Promise<ConnectResult> {
  const j = await invoke('gbp-connect', body);
  return {
    status: STATUSES.includes(j.status) ? j.status : 'reconnect',
    locations: ((j.locations as any[]) ?? []).map((l) => ({ account: l.account, location: l.location, title: l.title ?? '', city: l.city, takenByOther: !!l.takenByOther })),
    business: j.business ? toBusiness(j.business) : null,
  };
}
export const exchangeCode = (code: string) => connectCall({ action: 'exchange', serverAuthCode: code, redirectUri: 'postmessage' });
export const gbpLocations = () => connectCall({ action: 'locations' });
export const claimLocation = (o: LocationOption) => connectCall({ action: 'claim', account: o.account, location: o.location });

// ── Activity (activity_screen.dart) ────────────────────────────────────────
const SHOWN = ['reply_posted', 'reply_deleted', 'profile_edit', 'post_created', 'post_deleted', 'post_scheduled', 'post_schedule_cancelled', 'photo_added', 'photo_deleted'];
export async function activity(businessId: string) {
  const { data, error } = await supabase
    .from('owner_actions')
    .select('kind,detail,created_at')
    .eq('business_id', businessId)
    .in('kind', SHOWN)
    .order('created_at', { ascending: false })
    .limit(150);
  if (error) throw error;
  return (data ?? []).map((r: any) => ({ kind: r.kind as string, detail: r.detail as string | null, at: new Date(r.created_at) }));
}

const FIELDS: Record<string, string> = { description: 'description', hours: 'hours', specialHours: 'specialHours', phone: 'phone', website: 'website' };
const PHOTO_TYPES: Record<string, string> = { COVER: 'cover', PROFILE: 'profile', LOGO: 'logo', EXTERIOR: 'outside', INTERIOR: 'inside', PRODUCT: 'product', AT_WORK: 'atWork', TEAMS: 'team' };
const POST_NOUNS: Record<string, string> = { STANDARD: 'update', OFFER: 'offer', EVENT: 'event' };
const postNoun = (d?: string | null) => t(`activity.noun.${POST_NOUNS[(d ?? '').split(' ').pop() ?? ''] ?? 'post'}`);
const photoNoun = (d?: string | null) => t(`activity.photo.${PHOTO_TYPES[d ?? ''] ?? 'any'}`);

/** Plain-language line + icon, e.g. "Updated opening hours on Google". */
export function activityDisplay(kind: string, detail?: string | null): [string, string] {
  switch (kind) {
    case 'reply_posted':
      return ['reply', t('activity.replyPosted')];
    case 'reply_deleted':
      return ['delete', t('activity.replyDeleted')];
    case 'profile_edit':
      return ['edit', t('activity.profileEdit', { field: t(`activity.field.${FIELDS[detail ?? ''] ?? 'other'}`) })];
    case 'post_created':
      return (detail ?? '').startsWith('scheduled') ? ['schedule_send', t('activity.postPublished')] : ['campaign', t('activity.postedOnGoogle', { what: postNoun(detail) })];
    case 'post_deleted':
      return ['delete', t('activity.postDeleted')];
    case 'post_scheduled':
      return ['event_available', t('activity.postScheduled', { what: postNoun(detail) })];
    case 'post_schedule_cancelled':
      return ['event_busy', t('activity.scheduleCancelled')];
    case 'photo_added':
      return ['add_photo_alternate', t('activity.photoAdded', { what: photoNoun(detail) })];
    case 'photo_deleted':
      return ['hide_image', t('activity.photoDeleted')];
    default:
      return ['history', t('activity.changed')];
  }
}

// ── Notifications (notifications_screen.dart) ─────────────────────────────
export type AppNotification = { id: number; kind: string; title: string; body: string; route: string; createdAt: Date; unread: boolean };
export async function notifications(): Promise<AppNotification[]> {
  const { data, error } = await supabase.from('notifications').select('id,kind,title,body,route,created_at,read_at').order('created_at', { ascending: false }).limit(60);
  if (error) throw error;
  return (data ?? []).map((j: any) => ({
    id: Number(j.id),
    kind: j.kind ?? 'system',
    title: j.title ?? '',
    body: j.body ?? '',
    route: j.route ?? '/home',
    createdAt: new Date(j.created_at),
    unread: j.read_at == null,
  }));
}
export async function markNotificationRead(id: number) {
  const { error } = await supabase.from('notifications').update({ read_at: new Date().toISOString() }).eq('id', id);
  if (error) throw error;
}
export async function markAllNotificationsRead() {
  const { error } = await supabase.from('notifications').update({ read_at: new Date().toISOString() }).is('read_at', null);
  if (error) throw error;
}
export const notificationIcon = (kind: string) => ({ review: 'star', message: 'forum', post: 'campaign', profile: 'storefront' })[kind] ?? 'notifications';

// ── Reply templates (templates/reply_templates.dart) ───────────────────────
export type ReplyTemplate = { id: string; title: string; body: string };
export async function templates(businessId: string): Promise<ReplyTemplate[]> {
  const { data, error } = await supabase.from('reply_templates').select('id,title,body').eq('business_id', businessId).order('created_at');
  if (error) throw error;
  return data ?? [];
}
export async function saveTemplate(businessId: string, t: { id?: string; title: string; body: string }) {
  const row = { title: t.title.trim(), body: t.body.trim() };
  const { error } = t.id ? await supabase.from('reply_templates').update(row).eq('id', t.id) : await supabase.from('reply_templates').insert({ ...row, business_id: businessId });
  if (error) throw error;
}
export async function deleteTemplate(id: string) {
  const { error } = await supabase.from('reply_templates').delete().eq('id', id);
  if (error) throw error;
}
export const STARTER_TEMPLATES: [string, string][] = [
  ['Thank you', "Thank you, {name}! We're glad you chose {business} and hope to see you again soon."],
  ["Sorry it wasn't great", "Thank you for telling us, {name}. We're sorry your experience wasn't what it should be. Please speak to our team directly so we can put it right."],
  ['Rating only', 'Thank you for the rating, {name}! It means a lot to everyone at {business}.'],
];
export async function addStarterTemplates(businessId: string) {
  const { error } = await supabase.from('reply_templates').insert(STARTER_TEMPLATES.map(([title, body]) => ({ business_id: businessId, title, body })));
  if (error) throw error;
}

/** {business} → name; {name} → first name, or dropped with its leading comma/space. */
export function fillTemplate(body: string, reviewer: string | null | undefined, business: string) {
  const first = (reviewer ?? '').trim().split(/\s+/)[0] ?? '';
  const usable = /^\p{L}[\p{L}\p{M}'.-]{1,30}$/u.test(first) && first.toLowerCase() !== 'google';
  let out = body.split('{business}').join(business);
  out = usable ? out.split('{name}').join(first) : out.replace(/[,\s]*\{name\}/g, '');
  return out.trim();
}

// ── Profile photo (profile/user_avatar.dart) ───────────────────────────────
export function googlePhotoUrl(meta: Record<string, any> | undefined) {
  const url = (meta?.avatar_url ?? meta?.picture) as string | undefined;
  if (!url) return null;
  return url.replace(/=s\d+-c$/, '=s256-c');
}

export async function myPhotoUrl(): Promise<string | null> {
  const { data: u } = await supabase.auth.getUser();
  if (!u.user) return null;
  const { data } = await supabase.from('profiles').select('avatar_url').eq('id', u.user.id).maybeSingle();
  const url = data?.avatar_url as string | undefined;
  return url ? url : googlePhotoUrl(u.user.user_metadata);
}

/** Uploads to the public avatars bucket and points profiles.avatar_url at it (or back to Google). */
export async function setProfilePhoto(blob: Blob | 'google') {
  const { data: u } = await supabase.auth.getUser();
  const user = u.user!;
  const { data: row } = await supabase.from('profiles').select('avatar_url').eq('id', user.id).maybeSingle();
  const current = row?.avatar_url as string | undefined;
  const google = googlePhotoUrl(user.user_metadata);
  const usingOwn = !!current && current !== google && current.includes('/avatars/');
  let newUrl: string | null;
  if (blob === 'google') {
    newUrl = (user.user_metadata?.avatar_url as string) ?? null;
  } else {
    const path = `${user.id}/${randomId(16)}.jpg`;
    const { error } = await supabase.storage.from('avatars').upload(path, blob, { contentType: 'image/jpeg' });
    if (error) throw new Error('Could not upload the photo. Please try a smaller one.');
    newUrl = supabase.storage.from('avatars').getPublicUrl(path).data.publicUrl;
  }
  const { error } = await supabase.from('profiles').update({ avatar_url: newUrl }).eq('id', user.id);
  if (error) throw new Error('Could not change the photo right now. Please try again.');
  if (usingOwn) {
    const old = /\/avatars\/(.+)$/.exec(current!)?.[1];
    if (old) await supabase.storage.from('avatars').remove([old]).catch(() => {});
  }
}

export async function deleteAccount() {
  await invoke('account-delete', {}, 'Could not delete your account. Please try again.');
  await supabase.auth.signOut();
}

// ── Images: shrink like image_picker (maxWidth/maxHeight, JPEG 85) ─────────
export async function shrinkImage(file: File, max: number): Promise<{ blob: Blob; png: boolean; url: string }> {
  const png = file.type === 'image/png';
  const bmp = await createImageBitmap(file);
  const scale = Math.min(1, max / Math.max(bmp.width, bmp.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bmp.width * scale);
  canvas.height = Math.round(bmp.height * scale);
  canvas.getContext('2d')!.drawImage(bmp, 0, 0, canvas.width, canvas.height);
  const blob = await new Promise<Blob>((res, rej) => canvas.toBlob((b) => (b ? res(b) : rej(new Error('Could not read the photo.'))), png ? 'image/png' : 'image/jpeg', 0.85));
  return { blob, png, url: URL.createObjectURL(blob) };
}

// ── Review request log (build order step 4) ────────────────────────────────
// Rows record that the owner opened WhatsApp with a request (not that it was delivered).
// Owner-only, kept 90 days (see migration 20261127001000_review_requests.sql).
export type ReviewRequest = { id: string; name: string | null; phone: string; country: string; createdAt: Date };

export async function logReviewRequest(businessId: string, r: { name?: string; phone: string; country: string }) {
  const name = (r.name ?? '').trim().slice(0, 80);
  const { error } = await supabase.from('review_requests').insert({ business_id: businessId, customer_name: name || null, phone: r.phone, country: r.country });
  if (error) throw error;
}

export async function reviewRequests(businessId: string): Promise<ReviewRequest[]> {
  const { data, error } = await supabase
    .from('review_requests')
    .select('id,customer_name,phone,country,created_at')
    .eq('business_id', businessId)
    .order('created_at', { ascending: false })
    .limit(50);
  if (error) throw error;
  return (data ?? []).map((j: any) => ({ id: j.id, name: j.customer_name, phone: j.phone, country: j.country, createdAt: new Date(j.created_at) }));
}

export async function deleteReviewRequest(id: string) {
  const { error } = await supabase.from('review_requests').delete().eq('id', id);
  if (error) throw error;
}

// ── Plan (build order step 6) ─────────────────────────────────────────────────
// The owner's own subscriptions row (RLS: owner reads own; clients never write it).
export async function mySubscription(): Promise<import('./account').Subscription | null> {
  const { data, error } = await supabase.from('subscriptions').select('plan,status,current_period_end,provider').maybeSingle(); // not-an-icon
  if (error) throw error;
  if (!data) return null;
  return { plan: data.plan, status: data.status, periodEnd: data.current_period_end ? new Date(data.current_period_end) : null, provider: data.provider ?? null };
}

// ── Several QR codes with scan counts (migration 20261201000000_review_qr_codes.sql) ────────────────────────────
export type ReviewQr = { id: string; name: string; code: string; createdAt: Date; scans: number; openedGoogle: number; lastScan: Date | null };

export async function listReviewQrs(businessId: string): Promise<ReviewQr[]> {
  const { data, error } = await supabase.from('review_qr_codes').select('id,name,code,created_at').eq('business_id', businessId).order('created_at', { ascending: true });
  if (error) throw error;
  const stats = new Map<string, { scans: number; opened: number; last: Date | null }>();
  const { data: s } = await supabase.rpc('review_qr_stats', { p_business: businessId });
  for (const r of (s as any[]) ?? []) stats.set(r.qr_code_id, { scans: Number(r.scans), opened: Number(r.opened_google), last: r.last_scan ? new Date(r.last_scan) : null });
  return (data ?? []).map((r: any) => ({ id: r.id, name: r.name, code: r.code, createdAt: new Date(r.created_at), scans: stats.get(r.id)?.scans ?? 0, openedGoogle: stats.get(r.id)?.opened ?? 0, lastScan: stats.get(r.id)?.last ?? null }));
}

/** A short random lowercase code for the link (?q=code). */
export const newQrCode = () => Array.from(crypto.getRandomValues(new Uint8Array(8)), (n) => 'abcdefghijkmnpqrstuvwxyz23456789'[n % 32]).join('');

export async function addReviewQr(businessId: string, name: string) {
  const { error } = await supabase.from('review_qr_codes').insert({ business_id: businessId, name: name.trim(), code: newQrCode() });
  if (error) throw new Error(error.message.includes('at most 20') ? 'You can have up to 20 QR codes.' : 'Could not add the QR code. Please try again.');
}

export async function renameReviewQr(id: string, name: string) {
  const { error } = await supabase.from('review_qr_codes').update({ name: name.trim() }).eq('id', id);
  if (error) throw new Error('Could not rename it. Please try again.');
}

export async function deleteReviewQr(id: string) {
  const { error } = await supabase.from('review_qr_codes').delete().eq('id', id);
  if (error) throw new Error('Could not delete it. Please try again.');
}
