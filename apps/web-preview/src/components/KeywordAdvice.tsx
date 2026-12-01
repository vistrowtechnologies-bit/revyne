// Keyword advice for the Google stats screen: which of the business's real top
// search keywords are missing from its Google description and recent posts.
// Uses only what Google reports; RevYne has no search-volume data of its own.
import './../styles.keywords.css';
import { useQuery } from '../lib/query';
import { keywordGaps, type KeywordGap } from '../lib/api_keywords';
import { useBusiness, useStore } from '../store';
import { Card, Gap, Icon, SectionHeader } from '../ui';
import { CardLoading } from '../widgets';

function seen(g: KeywordGap) {
  return g.count != null ? `Google: ${g.count}` : g.below != null ? `Google: < ${g.below}` : '';
}

/** One tick: green check when the term is there, "Partly" when only some of its words are, a hollow circle when it is not. */
function Tick({ label, yes, partial }: { label: string; yes: boolean; partial: boolean }) {
  const state = yes ? 'yes' : partial ? 'partly' : 'no';
  return (
    <span className={`kwa-tick ${state}`}>
      <Icon name={yes ? 'check_circle' : partial ? 'pending' : 'radio_button_unchecked'} fill={yes} size={18} />
      <span>{label}</span>
      <span className="sr-only">{yes ? ': yes' : partial ? ': partly' : ': no'}</span>
    </span>
  );
}

export default function KeywordAdvice() {
  const s = useStore();
  const b = useBusiness();
  const q = useQuery(b.isVerified ? 'keyword-gaps' : null, keywordGaps);

  return (
    <div className="kwa">
      <Gap h={24} />
      <SectionHeader title="What people searched" />
      <Gap h={8} />
      <Card pad="6px 0">
        {!b.isVerified ? (
          <div className="muted kwa-note">Link your Google profile to see which of your search terms are missing from your profile.</div>
        ) : q.loading && !q.data ? (
          <CardLoading lines={3} />
        ) : q.error ? (
          <div className="kwa-note">
            <div className="muted">{q.error.message}</div>
            <button className="tbtn" onClick={q.reload}><Icon name="refresh" />Try again</button>
          </div>
        ) : q.data && q.data.keywordsSeen === 0 ? (
          <div className="muted kwa-note">Google has not shown search terms for your profile yet, so there is nothing to compare.</div>
        ) : q.data ? (
          <>
            {q.data.gaps.length === 0 && (
              <div className="kwa-note">
                <b>Nothing missing.</b>
                <div className="muted">Every search term Google showed appears in your description and in a recent post.</div>
              </div>
            )}
            {/* Every term Google reported (missing ones first), each with two ticks: in the description, in recent posts. */}
            {[...q.data.gaps, ...q.data.covered].map((g, i) => (
              <div key={g.keyword + i}>
                {(i > 0 || q.data!.gaps.length === 0) && <hr className="divider" style={{ margin: '0 16px' }} />}
                <div className="kwa-item">
                  <div className="row" style={{ gap: 8 }}>
                    <span className="grow kwa-kw">{g.keyword}</span>
                    {seen(g) && <span className="kwa-seen">{seen(g)}</span>}
                  </div>
                  <div className="kwa-ticks">
                    <Tick label="In your description" yes={g.inDescription} partial={g.partialDescription} />
                    <Tick label="In recent posts" yes={g.inPosts} partial={g.partialPosts} />
                  </div>
                  {g.missing !== 'none' && g.reason && <div className="muted kwa-reason">{g.reason}</div>}
                  {g.missing !== 'none' && (
                    <button className="tbtn kwa-go" onClick={() => s.go('new-post', 'topic=' + encodeURIComponent(g.keyword))}>
                      <Icon name="edit" />Write a post about this
                    </button>
                  )}
                </div>
              </div>
            ))}
            {q.data.descriptionEmpty && (
              <div className="kwa-note muted">Your Google description is empty, so every term counts as missing from it.</div>
            )}
            {q.data.postsChecked === null && (
              <div className="kwa-note muted">RevYne could not read your recent posts just now, so post checks may be wrong.</div>
            )}
          </>
        ) : null}
      </Card>
      <Gap h={8} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
        Google gives keyword hints, not rankings, and RevYne does not know how many people search for a term. Numbers shown are exactly what Google reports for your profile, and
        "&lt; N" means Google hides a small count. Missing only means the words are not written in your description or recent posts; adding them does not guarantee a better position. Write posts in your own words and check them before publishing.
      </div>
    </div>
  );
}
