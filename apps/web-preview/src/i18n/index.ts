// Tiny dependency-free i18n. t(key, params?) never throws and falls back to English.
// Language lives in localStorage `revyne.lang` ('en' default). Components that call t() must call useLang()
// so they re-render when the language changes.
import { useSyncExternalStore } from 'react';
import en, { type Key } from './en';
import hi from './hi';

export type Lang = 'en' | 'hi';
export type { Key };
const STORE = 'revyne.lang';
const DICTS: Record<Lang, Record<string, string>> = { en, hi };
const listeners = new Set<() => void>();

function read(): Lang {
  try { return localStorage.getItem(STORE) === 'hi' ? 'hi' : 'en'; } catch { return 'en'; }
}
let lang: Lang = read();

export const getLang = (): Lang => lang;
export function setLang(next: Lang) {
  lang = next === 'hi' ? 'hi' : 'en';
  try { localStorage.setItem(STORE, lang); } catch { /* private mode: still switches for this visit */ }
  try { document.documentElement.lang = lang; } catch { /* no document */ }
  listeners.forEach((l) => l());
}
const subscribe = (cb: () => void) => { listeners.add(cb); return () => { listeners.delete(cb); }; };
export const useLang = (): Lang => useSyncExternalStore(subscribe, getLang, () => 'en' as Lang);

export function t(key: Key | (string & {}), params?: Record<string, string | number>, forLang: Lang = lang): string {
  let s = DICTS[forLang]?.[key] ?? en[key as Key] ?? String(key);
  if (params) {
    try { s = s.replace(/\{(\w+)\}/g, (m, k: string) => (k in params ? String(params[k]) : m)); } catch { /* keep s */ }
  }
  return s;
}

/** Plural helper: tn('x.reviews', n) reads 'x.reviews.one' when n is 1, otherwise 'x.reviews.other'. {n} is filled in unless params overrides it. */
export function tn(base: string, n: number, params?: Record<string, string | number>): string {
  return t(`${base}.${n === 1 ? 'one' : 'other'}`, { n, ...params });
}
