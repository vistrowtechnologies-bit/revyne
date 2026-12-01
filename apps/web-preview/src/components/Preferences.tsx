// Products, reply tone and review languages form. Shared by onboarding and Account, and kept in
// its own file so opening Account does not also load the whole onboarding screen.
import { useState } from 'react';
import { MAX_PRODUCTS, MAX_REVIEW_LANGUAGES, REPLY_TONES, REVIEW_LANGUAGES } from '../lib/options';
import { Card, Gap, GradientButton, Icon, SectionHeader, SelectChip } from '../ui';

export function Preferences(p: {
  products: string[];
  setProducts: (v: string[]) => void;
  tone: string;
  setTone: (v: string) => void;
  languages: string[];
  setLanguages: (v: string[]) => void;
  error: string | null;
  busy: boolean;
  onSave: () => void;
  saveLabel?: string;
  compact?: boolean;
  /** Account edits the tone as its own pencil field, so the form leaves it out. */
  hideTone?: boolean;
}) {
  const [text, setText] = useState('');
  const atLimit = p.products.length >= MAX_PRODUCTS;
  const add = () => {
    const v = text.trim();
    if (!v || v.length > 60 || atLimit || p.products.some((x) => x.toLowerCase() === v.toLowerCase())) return;
    p.setProducts([...p.products, v]);
    setText('');
  };
  const toggle = (code: string) => {
    if (p.languages.includes(code)) {
      if (p.languages.length > 1) p.setLanguages(p.languages.filter((c) => c !== code));
    } else if (p.languages.length < MAX_REVIEW_LANGUAGES) p.setLanguages([...p.languages, code]);
  };
  return (
    <>
      {p.compact ? <SectionHeader title="Products & services" /> : (
        <>
          <h2 className="h-small">What do customers come to you for?</h2>
          <div className="muted" style={{ marginTop: 4 }}>Customers can tap these when writing their review, so it reflects their real visit.</div>
        </>
      )}
      <Gap h={p.compact ? 8 : 16} />
      <div className="field">
        <input
          className="input"
          style={{ paddingRight: 52 }}
          disabled={atLimit}
          aria-label="Add a product or service"
          value={text}
          maxLength={60}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && add()}
          placeholder={atLimit ? `Limit of ${MAX_PRODUCTS} reached` : 'e.g. Kaju katli, Haircut, Eye test'}
        />
        <button className="ibtn" aria-label="Add" onClick={add} disabled={atLimit} style={{ position: 'absolute', right: 8, top: 7 }}><Icon name="add" color="var(--violet)" /></button>
      </div>
      <Gap h={8} />
      <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
        {p.products.map((x) => (
          <span key={x} className="row" style={{ gap: 4, padding: '6px 8px 6px 14px', borderRadius: 999, background: 'var(--violet50)', fontWeight: 600, fontSize: 'var(--fs-body)' }}>
            {x}
            <button className="ibtn" style={{ width: 24, height: 24 }} aria-label={`Remove ${x}`} onClick={() => p.setProducts(p.products.filter((y) => y !== x))}><Icon name="close" size={16} /></button>
          </span>
        ))}
      </div>
      {!p.hideTone && (<>
      <Gap h={24} />
      <SectionHeader title={p.compact ? 'Reply tone' : 'How should replies sound?'} />
      <Gap h={8} />
      {p.compact ? (
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          {REPLY_TONES.map(([v, l]) => <SelectChip key={v} label={l} selected={p.tone === v} onClick={() => p.setTone(v)} />)}
        </div>
      ) : (
        <div className="col" style={{ gap: 8 }}>
          {REPLY_TONES.map(([v, l, ex]) => (
            <Card key={v} pad="12px 16px" onClick={() => p.setTone(v)} style={{ background: p.tone === v ? 'var(--violet50)' : undefined }}>
              <div className="row" style={{ gap: 12 }}>
                <Icon name={p.tone === v ? 'radio_button_checked' : 'radio_button_unchecked'} color="var(--violet)" />
                <div>
                  <div style={{ fontWeight: 700 }}>{l}</div>
                  <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>"{ex}"</div>
                </div>
              </div>
            </Card>
          ))}
        </div>
      )}
      </>)}
      <Gap h={p.compact ? 24 : 16} />
      <SectionHeader title="Review languages for customers" />
      {!p.compact && <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{p.languages.length} selected (up to {MAX_REVIEW_LANGUAGES})</div>}
      <Gap h={8} />
      <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
        {REVIEW_LANGUAGES.map(([c, l]) => <SelectChip key={c} label={l} selected={p.languages.includes(c)} onClick={() => toggle(c)} />)}
      </div>
      {p.error && <p style={{ color: 'var(--danger)' }}>{p.error}</p>}
      <Gap h={24} />
      <GradientButton label={p.saveLabel ?? 'Save and finish'} busy={p.busy} onClick={p.onSave} />
    </>
  );
}
