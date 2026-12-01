// SAMPLE DATA for visual checks. Everything here is made up (a fictional "Sample Sweets" shop).
// Used only by demo.html; the real app never imports this file, and `vite build` does not ship it.
import type { Session } from '@supabase/supabase-js';
import { prime } from '../lib/query';
import { normalizeSettings } from '../lib/replySettings';
import type * as api from '../lib/api';

const DAY = 86_400_000;
const ago = (days: number, hours = 0) => new Date(Date.now() - days * DAY - hours * 3_600_000);
const tile = (c1: string, c2: string, label: string) =>
  `data:image/svg+xml;utf8,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="400" height="400"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c1}"/><stop offset="1" stop-color="${c2}"/></linearGradient></defs><rect width="400" height="400" fill="url(#g)"/><text x="200" y="210" font-family="sans-serif" font-size="30" fill="#fff" text-anchor="middle">${label}</text></svg>`)}`;

export const demoSession = { user: { id: 'demo', email: 'owner@example.com', user_metadata: { full_name: 'Sample Owner' } } } as unknown as Session;

export const demoBusiness = {
  id: 'demo-business', ownerId: 'demo', name: 'Sample Sweets', publicSlug: 'sample-sweets', category: 'Sweet shop', city: 'Pune',
  address: 'Shop 4, Sample Road, Pune 411001', phone: '020 0000 0000', googleReviewUrl: 'https://example.com/review', gbpLocation: 'locations/demo', verifiedAt: ago(30).toISOString(),
  products: [], reviewLanguages: ['en', 'hi'], replyTone: 'warm', replySettings: normalizeSettings({}), isVerified: true,
} as unknown as api.Business;

export function primeDemoData() {
  const hours = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY'].map((day) => ({ day, open: '10:00', close: '19:00' }));
  const daily = Array.from({ length: 28 }, (_, i) => ({ date: ago(27 - i), views: 10 + ((i * 7) % 13) + Math.floor(i / 4), actions: 1 + ((i * 3) % 6) }));
  const totals = { searchViews: 300, mapsViews: 120, calls: 12, directions: 8, websiteClicks: 5, chats: 1, views: 420, actions: 26 };
  const before = { ...totals, calls: 9, directions: 8, websiteClicks: 6, views: 380, actions: 24 };
  // Reports: last month (the screen's default) with its daily line.
  const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  const nowD = new Date();
  const mStart = new Date(nowD.getFullYear(), nowD.getMonth() - 1, 1);
  const mEnd = new Date(nowD.getFullYear(), nowD.getMonth(), 0);
  const mDaily = Array.from({ length: mEnd.getDate() }, (_, i) => ({ date: new Date(mStart.getFullYear(), mStart.getMonth(), i + 1), views: 9 + ((i * 5) % 11) + Math.floor(i / 5), actions: 1 + ((i * 3) % 5) }));
  prime(`insights:${iso(mStart)}_${iso(mEnd)}`, { days: mEnd.getDate(), start: mStart, end: mEnd, totals, previous: before, daily: mDaily, keywords: [] });
  prime(`report:${mStart.getFullYear()}-${mStart.getMonth() + 1}`, {
    month: mStart, businessName: 'Sample Sweets', city: 'Pune', complete: true, statsThrough: mEnd, google: totals, previousGoogle: before,
    reviews: { received: 6, replied: 5, averageRating: 4.5 }, ratingAverage: 4.4, ratingTotal: 38, postsPublished: 3, offers: 1, events: 0,
    searches: [{ keyword: 'sweet shop near me', label: '120' }, { keyword: 'kaju katli', label: '60' }, { keyword: 'diwali gift boxes', label: '< 15' }],
    pageVisits: 41, wentToGoogle: 17, privateMessages: 2,
  } as api.MonthlyReport);
  prime('insights:28', { days: 28, start: ago(28), end: ago(0), totals, previous: before, daily, keywords: [{ keyword: 'sweet shop near me', label: '120' }, { keyword: 'kaju katli', label: '60' }, { keyword: 'diwali gift boxes', label: '< 15' }] });
  prime('insights:7', { days: 7, start: ago(7), end: ago(0), totals: { ...totals, views: 110 }, previous: { ...before, views: 100 }, daily: daily.slice(-7), keywords: [] });
  prime('insights:90', { days: 90, start: ago(90), end: ago(0), totals: { ...totals, views: 1300 }, previous: { ...before, views: 1180 }, daily, keywords: [] });
  const partial = new URLSearchParams(location.search).get('empty') === 'profile'; // demo.html?empty=profile: steps part-way done
  prime('profile', { profile: { title: 'Sample Sweets', description: partial ? '' : 'Family sweet shop in Pune making fresh kaju katli, besan laddoo and seasonal sweets every morning. Gift boxes for Diwali, weddings and office events.', phone: partial ? '' : '020 0000 0000', website: partial ? '' : 'https://example.com', hours, specialHours: [], primaryCategory: 'Sweet shop', additionalCategories: ['Bakery'], splitHours: false, hasPendingEdits: false, googleUpdated: false, mapsUri: 'https://maps.google.com/?cid=1' }, score: 73, items: [], tasks: [{ key: 'photos', label: 'Add 5 more photos', earned: 3, max: 8, tip: 'Profiles with photos get more calls', action: 'photos' }, { key: 'posts', label: 'Post once this week', earned: 0, max: 5, tip: 'Fresh posts keep your profile active', action: 'posts' }, { key: 'reply', label: 'Reply to 2 waiting reviews', earned: 0, max: 4, tip: null, action: 'reply' }] });
  const reviews: api.GoogleReview[] = [
    { id: 'r1', reviewer: 'Asha Kulkarni', rating: 5, comment: 'Best kaju katli in Pune. Fresh and not too sweet.', displayComment: 'Best kaju katli in Pune. Fresh and not too sweet.', createdAt: ago(1), reply: null, needsReply: true },
    { id: 'r2', reviewer: 'Rohit Shah', rating: 4, comment: 'Good sweets, a little crowded on weekends.', displayComment: 'Good sweets, a little crowded on weekends.', createdAt: ago(3), reply: null, needsReply: true },
    { id: 'r3', reviewer: 'Meera Joshi', rating: 2, comment: 'Gift box arrived late for our event.', displayComment: 'Gift box arrived late for our event.', createdAt: ago(6), reply: null, needsReply: true },
    { id: 'r4', reviewer: 'Imran Sheikh', rating: 5, comment: 'Lovely besan laddoo, will order again.', displayComment: 'Lovely besan laddoo, will order again.', createdAt: ago(9), reply: 'Thank you, Imran! We hope to see you again soon.', needsReply: false },
    { id: 'r5', reviewer: 'Priya Nair', rating: 5, comment: '', displayComment: '', createdAt: ago(13), reply: 'Thank you for the rating, Priya!', needsReply: false },
    { id: 'r6', reviewer: 'Karan Mehta', rating: 3, comment: 'Average. Prices have gone up.', displayComment: 'Average. Prices have gone up.', createdAt: ago(20), reply: 'Thank you for telling us, Karan. We are sorry it was not better.', needsReply: false },
    { id: 'r7', reviewer: 'Sneha Patil', rating: 5, comment: 'Always fresh.', displayComment: 'Always fresh.', createdAt: ago(27), reply: 'Thank you, Sneha!', needsReply: false },
    { id: 'r8', reviewer: 'Vikram Rao', rating: 4, comment: 'Nice packaging.', displayComment: 'Nice packaging.', createdAt: ago(41), reply: 'Thank you, Vikram!', needsReply: false },
  ];
  prime('greviews', { reviews, averageRating: 4.4, totalCount: 38, nextPageToken: null });
  prime('feedback', [
    { id: 'f1', message: 'Order was packed well but one box was damaged.', createdAt: ago(0, 5), rating: 3, contactName: 'Sample Customer', contact: '+91 90000 00000', readAt: null, unread: true },
    { id: 'f2', message: 'Please add sugar-free options.', createdAt: ago(4), rating: 4, contactName: null, contact: null, readAt: ago(3).toISOString(), unread: false },
  ] as api.Feedback[]);
  prime('dashboard', { visits7d: 40, visitsPrev7d: 31, google7d: 28, googlePrev7d: 22, avgRating30d: 4.5, visitsTotal: 212, unreadFeedback: 1, daily: Array.from({ length: 7 }, (_, i) => ({ day: ago(6 - i), visits: 3 + i, google: 2 + (i % 3) })) });
  prime('posts', [
    { name: 'p1', type: 'STANDARD', summary: 'Fresh kaju katli every morning. Come early for the warm batch!', title: '', state: 'LIVE', createdAt: ago(2), photoUrl: tile('#B02FE5', '#363DDD', 'Sample post'), searchUrl: 'https://example.com/post1' },
    { name: 'p2', type: 'OFFER', summary: 'Diwali gift boxes: order by 5 Nov.', title: 'Diwali gift boxes', state: 'PROCESSING', createdAt: ago(0, 6), photoUrl: null, searchUrl: null },
    { name: 'p3', type: 'STANDARD', summary: 'Besan laddoo is back for the weekend, made with desi ghee.', title: '', state: 'LIVE', createdAt: ago(12), photoUrl: tile('#6334E2', '#E85D9E', 'Laddoo'), searchUrl: null },
    { name: 'p4', type: 'EVENT', summary: 'Sweet-making demo this Sunday at 11 am. All welcome.', title: 'Sweet-making demo', state: 'LIVE', createdAt: ago(40), photoUrl: null, searchUrl: null },
    { name: 'p5', type: 'STANDARD', summary: 'Thank you for 500 reviews!', title: '', state: 'LIVE', createdAt: ago(120), photoUrl: null, searchUrl: null },
    { name: 'p6', type: 'STANDARD', summary: 'Call 98765 43210 for the best price on bulk orders.', title: '', state: 'REJECTED', createdAt: ago(5), photoUrl: null, searchUrl: null },
  ] as api.GbpPost[]);
  prime('media:demo/laddoo.jpg', tile('#6334E2', '#E85D9E', 'Laddoo'));
  prime('scheduled', [
    { id: 's1', type: 'STANDARD', summary: 'Weekend special: besan laddoo box, fresh from 10 am.', title: null, publishAt: new Date(Date.now() + 2 * DAY), status: 'pending', error: null, mediaPath: 'demo/laddoo.jpg' },
    { id: 's2', type: 'STANDARD', summary: 'Namkeen tasting this Saturday evening.', title: null, publishAt: ago(1), status: 'failed', error: 'Google could not publish this post. Please try again.' },
  ] as api.ScheduledPost[]);
  const cats: [string, string, string, string][] = [
    ['COVER', 'Shop front', '#6334E2', '#B02FE5'], ['LOGO', 'Logo', '#363DDD', '#6334E2'],
    ['EXTERIOR', 'Outside 1', '#B02FE5', '#E85D9E'], ['EXTERIOR', 'Outside 2', '#461BBB', '#6334E2'],
    ['INTERIOR', 'Counter', '#2B1174', '#6334E2'], ['INTERIOR', 'Seating', '#6334E2', '#363DDD'], ['INTERIOR', 'Display', '#363DDD', '#B02FE5'],
    ['PRODUCT', 'Kaju katli', '#B02FE5', '#363DDD'], ['PRODUCT', 'Gift box', '#461BBB', '#B02FE5'],
    ['AT_WORK', 'Making sweets', '#6334E2', '#2B1174'],
    ['ADDITIONAL', 'Other', '#363DDD', '#6334E2'],
  ];
  prime('photos', { photos: cats.map(([category, l, a, b], i) => ({ name: `ph${i}`, url: tile(a, b, l), thumbnailUrl: tile(a, b, l), category })), total: cats.length, nextPageToken: null });
  prime('suggestion-history', [
    { id: 'h1', weekStart: '2026-11-23', topic: 'Diwali gift boxes', kind: 'festival', festival: 'Diwali', summary: 'Diwali is coming: our gift boxes are ready to order.', imageHint: '', status: 'new' },
    { id: 'h2', weekStart: '2026-11-16', topic: 'Besan laddoo weekend', kind: 'evergreen', festival: null, summary: 'Fresh besan laddoo, made with desi ghee. Come in for the warm batch.', imageHint: '', status: 'used' },
    { id: 'h3', weekStart: '2026-11-09', topic: 'Bhai Dooj sweets', kind: 'festival', festival: 'Bhai Dooj', summary: 'Pick up a sweet box for your brother or sister this Bhai Dooj.', imageHint: '', status: 'dismissed' },
    { id: 'h4', weekStart: '2026-11-02', topic: 'Our story', kind: 'evergreen', festival: null, summary: 'Three generations of sweet-making in Pune.', imageHint: '', status: 'used' },
  ]);
  prime('suggestion', { id: 'sg1', weekStart: '2026-11-23', topic: 'Diwali gift boxes', kind: 'festival', festival: 'Diwali', summary: 'Diwali is coming: our gift boxes of kaju katli and besan laddoo are ready to order. Tell us your date and we will pack it fresh.', imageHint: 'a decorated gift box with sweets', status: 'new' });
  // demo.html?empty=requests shows the empty request log
  prime('requests', new URLSearchParams(location.search).get('empty') === 'requests' ? [] : [{ id: 'q1', name: 'Asha', phone: '919000000001', country: 'IN', createdAt: ago(0, 3) }, { id: 'q2', name: null, phone: '971500000000', country: 'AE', createdAt: ago(2) }] as api.ReviewRequest[]);
  prime('qrs', [
    { id: 'qr1', name: 'Counter', code: 'counter1', createdAt: ago(20), scans: 14, openedGoogle: 6, lastScan: ago(0, 2) },
    { id: 'qr2', name: 'Table 4', code: 'table4ab', createdAt: ago(9), scans: 1, openedGoogle: 0, lastScan: ago(3) },
    { id: 'qr3', name: 'Leaflet', code: 'leaflet9', createdAt: ago(2), scans: 0, openedGoogle: 0, lastScan: null },
  ] as api.ReviewQr[]);
  prime('templates', [{ id: 't1', title: 'Thank you', body: "Thank you, {name}! We're glad you chose {business}." }, { id: 't2', title: "Sorry it wasn't great", body: "Thank you for telling us, {name}. We're sorry." }]);
  prime('activity', [{ kind: 'reply_posted', detail: null, at: ago(1) }, { kind: 'post_created', detail: 'standard', at: ago(2) }, { kind: 'photo_added', detail: null, at: ago(5) }]);
  prime('notifications', [{ id: 1, kind: 'review', title: 'New 5-star review', body: 'Asha Kulkarni reviewed Sample Sweets', route: '/reviews?tab=google', createdAt: ago(1), unread: true }, { id: 2, kind: 'message', title: 'New private message', body: 'Sample Customer sent you a message', route: '/reviews?tab=private', createdAt: ago(0, 5), unread: true }]);
  prime('visits', [{ id: 'v1', createdAt: ago(0, 2), rating: 5, highlights: ['Kaju katli'], text: null, copied: true, openedGoogle: true }, { id: 'v2', createdAt: ago(1), rating: 4, highlights: [], text: null, copied: false, openedGoogle: false }]);
  prime('subscription', null);
  prime('photo', null);
  prime('keyword-gaps', { gaps: [{ keyword: 'diwali gift boxes', count: null, below: 15, inDescription: true, inPosts: false, partialDescription: false, partialPosts: false, missing: 'posts', reason: 'In your description but not in recent posts.' }], covered: [{ keyword: 'kaju katli', count: 60, below: null, inDescription: true, inPosts: true, partialDescription: false, partialPosts: false, missing: 'none', reason: '' }], skippedBrand: [], descriptionEmpty: false, postsChecked: 2, keywordsSeen: 3 });
}
