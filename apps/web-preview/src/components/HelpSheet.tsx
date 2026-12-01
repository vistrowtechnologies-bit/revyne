// In-app Help (SCREEN_BRIEF Account / Help): a short form that opens a prefilled email, a WhatsApp button when a support
// number is set, and a few true answers. No sales line. Nothing is sent by RevYne itself: the owner presses send.
import { useState } from 'react';
import { CONTACT_EMAIL, SUPPORT_WHATSAPP } from '../lib/appLinks';
import { useBusiness, useUser } from '../store';
import { Gap, Icon, Sheet } from '../ui';

const TOPICS = ['Reviews and replies', 'Google profile', 'Posts and photos', 'Get Reviews (QR, WhatsApp)', 'My plan', 'Something else'];
const ANSWERS: [string, string][] = [
  ['Does RevYne post anything by itself?', 'No. Every reply, post and photo waits for you. You see it, edit it if you like, and confirm before it goes to Google.'],
  ['Why are my Google numbers a few days old?', 'Google reports profile views, calls and directions with a delay of 2 to 3 days. RevYne shows exactly what Google reports.'],
  ['How do I ask customers for reviews?', 'Open Get Reviews. Show the QR poster, share your review link, or open a WhatsApp message to one customer and press send yourself. Every rating gets the option to post on Google.'],
  ['How do I delete my account?', 'Account, then Sign out & delete. The page lists exactly what is removed. Reviews, posts and photos already on Google stay on Google.'],
];

export default function HelpSheet({ onClose }: { onClose: () => void }) {
  const b = useBusiness();
  const user = useUser();
  const [topic, setTopic] = useState(TOPICS[0]);
  const [msg, setMsg] = useState('');
  const ok = msg.trim().length >= 10;
  const body = `${msg.trim()}\n\n---\nBusiness: ${b.name}${b.city ? `, ${b.city}` : ''}\nAccount: ${user.email ?? ''}\nSent from: RevYne web`;
  const mail = `mailto:${CONTACT_EMAIL}?subject=${encodeURIComponent(`RevYne help: ${topic}`)}&body=${encodeURIComponent(body)}`;
  const wa = SUPPORT_WHATSAPP ? `https://wa.me/${SUPPORT_WHATSAPP}?text=${encodeURIComponent(`Hi RevYne, I need help with ${topic.toLowerCase()} (${b.name}).`)}` : '';
  return (
    <Sheet label="Help" onClose={onClose}>
      <h2 className="h-small">Help</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>Tell us what you need. A real person replies.</div>
      <Gap h={16} />
      <label className="rs-label" htmlFor="help-topic">What is it about?</label>
      <select id="help-topic" className="kit-input" style={{ height: 44 }} value={topic} onChange={(e) => setTopic(e.target.value)}>
        {TOPICS.map((t) => <option key={t}>{t}</option>)}
      </select>
      <Gap h={12} />
      <label className="rs-label" htmlFor="help-msg">Your message</label>
      <textarea id="help-msg" className="input" rows={4} maxLength={1000} value={msg} onChange={(e) => setMsg(e.target.value)} placeholder="What happened, and what did you expect?" />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)', marginTop: 4 }}>At least 10 characters. This opens your email app with the message filled in; you press send.</div>
      <div className="sticky-actions">
        <div className="row" style={{ gap: 8, flexWrap: 'wrap' }}>
          <a className="btn-primary" aria-disabled={!ok} href={ok ? mail : undefined} onClick={(e) => { if (!ok) e.preventDefault(); }} style={!ok ? { opacity: 0.55, pointerEvents: 'none' } : undefined}><Icon name="send" />Email support</a>
          {wa && <a className="btn-card" href={wa} target="_blank" rel="noopener noreferrer"><Icon name="chat_bubble" />WhatsApp</a>}
        </div>
      </div>
      <Gap h={8} />
      <div className="rs-label">Quick answers</div>
      <div className="col">
        {ANSWERS.map(([q, a]) => (
          <details key={q} className="help-q">
            <summary>{q}</summary>
            <p>{a}</p>
          </details>
        ))}
      </div>
    </Sheet>
  );
}
