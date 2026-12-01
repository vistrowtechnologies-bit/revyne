// In-app Help (SCREEN_BRIEF Account / Help): a short form that opens a prefilled email, a WhatsApp button when a support
// number is set, and a few true answers. No sales line. Nothing is sent by RevYne itself: the owner presses send.
import { useState } from 'react';
import { CONTACT_EMAIL, SUPPORT_WHATSAPP } from '../lib/appLinks';
import { useBusiness, useUser } from '../store';
import { Gap, Icon, Sheet } from '../ui';
import { t, useLang } from '../i18n';

const TOPICS = ['Reviews and replies', 'Google profile', 'Posts and photos', 'Get Reviews (QR, WhatsApp)', 'My plan', 'Something else'];
const ANSWERS = [0, 1, 2, 3];

export default function HelpSheet({ onClose }: { onClose: () => void }) {
  useLang();
  const b = useBusiness();
  const user = useUser();
  const [topic, setTopic] = useState(TOPICS[0]);
  const [msg, setMsg] = useState('');
  const ok = msg.trim().length >= 10;
  const body = `${msg.trim()}\n\n---\nBusiness: ${b.name}${b.city ? `, ${b.city}` : ''}\nAccount: ${user.email ?? ''}\nSent from: RevYne web`;
  const mail = `mailto:${CONTACT_EMAIL}?subject=${encodeURIComponent(`RevYne help: ${topic}`)}&body=${encodeURIComponent(body)}`;
  const wa = SUPPORT_WHATSAPP ? `https://wa.me/${SUPPORT_WHATSAPP}?text=${encodeURIComponent(`Hi RevYne, I need help with ${topic.toLowerCase()} (${b.name}).`)}` : '';
  return (
    <Sheet label={t('help.title')} onClose={onClose}>
      <h2 className="h-small">{t('help.title')}</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('help.intro')}</div>
      <Gap h={16} />
      <label className="rs-label" htmlFor="help-topic">{t('help.topicLabel')}</label>
      <select id="help-topic" className="kit-input" style={{ height: 44 }} value={topic} onChange={(e) => setTopic(e.target.value)}>
        {TOPICS.map((x, i) => <option key={x} value={x}>{t(`help.topic.${i}`)}</option>)}
      </select>
      <Gap h={12} />
      <label className="rs-label" htmlFor="help-msg">{t('help.msgLabel')}</label>
      <textarea id="help-msg" className="input" rows={4} maxLength={1000} value={msg} onChange={(e) => setMsg(e.target.value)} placeholder={t('help.msgPlaceholder')} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>{t('help.msgNote')}</div>
      <div className="sticky-actions">
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          <a className="btn-primary" aria-disabled={!ok} href={ok ? mail : undefined} onClick={(e) => { if (!ok) e.preventDefault(); }} style={!ok ? { opacity: 0.55, pointerEvents: 'none' } : undefined}><Icon name="send" />{t('help.emailSupport')}</a>
          {wa && <a className="btn-card" href={wa} target="_blank" rel="noopener noreferrer"><Icon name="chat_bubble" />WhatsApp</a>}
        </div>
      </div>
      <Gap h={8} />
      <div className="rs-label">{t('help.quick')}</div>
      <div className="col">
        {ANSWERS.map((i) => (
          <details key={i} className="help-q">
            <summary>{t(`help.q.${i}`)}</summary>
            <p>{t(`help.a.${i}`)}</p>
          </details>
        ))}
      </div>
    </Sheet>
  );
}
