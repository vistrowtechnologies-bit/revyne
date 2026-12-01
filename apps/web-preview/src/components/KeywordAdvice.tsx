// Keyword advice for the Google stats screen: which of the business's real top
// search keywords are missing from its Google description and recent posts.
// Uses only what Google reports; RevYne has no search-volume data of its own.
import './../styles.keywords.css';
import { useQuery } from '../lib/query';
import { keywordGaps, type KeywordGap } from '../lib/api_keywords';
import { useBusiness, useStore } from '../store';
import { Card, Gap, Icon, SectionHeader } from '../ui';
import { CardLoading } from '../widgets';
import { t, useLang } from '../i18n';

function seen(g: KeywordGap) {
  return g.count != null ? t('kwa.google', { n: g.count }) : g.below != null ? t('kwa.googleBelow', { n: g.below }) : '';
}

/** One tick: green check when the term is there, "Partly" when only some of its words are, a hollow circle when it is not. */
function Tick({ label, yes, partial }: { label: string; yes: boolean; partial: boolean }) {
  const state = yes ? 'yes' : partial ? 'partly' : 'no';
  return (
    <span className={`kwa-tick ${state}`}>
      <Icon name={yes ? 'check_circle' : partial ? 'pending' : 'radio_button_unchecked'} fill={yes} size={18} />
      <span>{label}</span>
      <span className="sr-only">{yes ? t('kwa.yes') : partial ? t('kwa.partly') : t('kwa.no')}</span>
    </span>
  );
}

export default function KeywordAdvice() {
  const s = useStore();
  useLang();
  const b = useBusiness();
  const q = useQuery(b.isVerified ? 'keyword-gaps' : null, keywordGaps);

  return (
    <div className="kwa">
      <Gap h={24} />
      <SectionHeader title={t('kwa.title')} />
      <Gap h={8} />
      <Card pad="6px 0">
        {!b.isVerified ? (
          <div className="muted kwa-note">{t('kwa.link')}</div>
        ) : q.loading && !q.data ? (
          <CardLoading lines={3} />
        ) : q.error ? (
          <div className="kwa-note">
            <div className="muted">{q.error.message}</div>
            <button className="tbtn" onClick={q.reload}><Icon name="refresh" />{t('common.tryAgain')}</button>
          </div>
        ) : q.data && q.data.keywordsSeen === 0 ? (
          <div className="muted kwa-note">{t('kwa.noTerms')}</div>
        ) : q.data ? (
          <>
            {q.data.gaps.length === 0 && (
              <div className="kwa-note">
                <b>{t('kwa.nothingMissing')}</b>
                <div className="muted">{t('kwa.nothingMissingBody')}</div>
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
                    <Tick label={t('kwa.inDescription')} yes={g.inDescription} partial={g.partialDescription} />
                    <Tick label={t('kwa.inPosts')} yes={g.inPosts} partial={g.partialPosts} />
                  </div>
                  {g.missing !== 'none' && g.reason && <div className="muted kwa-reason">{g.reason}</div>}
                  {g.missing !== 'none' && (
                    <button className="tbtn kwa-go" onClick={() => s.go('new-post', 'topic=' + encodeURIComponent(g.keyword))}>
                      <Icon name="edit" />{t('kwa.writePost')}
                    </button>
                  )}
                </div>
              </div>
            ))}
            {q.data.descriptionEmpty && (
              <div className="kwa-note muted">{t('kwa.descEmpty')}</div>
            )}
            {q.data.postsChecked === null && (
              <div className="kwa-note muted">{t('kwa.postsUnread')}</div>
            )}
          </>
        ) : null}
      </Card>
      <Gap h={8} />
      <div className="muted" style={{ fontSize: 'var(--fs-chip)' }}>
        {t('kwa.disclaimer')}
      </div>
    </div>
  );
}
