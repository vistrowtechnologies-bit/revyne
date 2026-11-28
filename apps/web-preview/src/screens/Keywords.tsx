// Keywords page (navigation change, 27 Nov): the keyword advice moved out of Google stats.
import { PageHead } from '../components/kit';
import KeywordAdvice from '../components/KeywordAdvice';
import { useStore } from '../store';
import { Gap, Icon } from '../ui';

export default function KeywordsScreen() {
  const s = useStore();
  return (
    <div className="page keywords-page">
      <PageHead
        title="Keywords"
        subtitle={<div className="muted" style={{ fontSize: 'var(--fs-card-title)', marginTop: 6 }}>Words people searched to find you, and which of them your profile is missing.</div>}
        action={<button className="obtn" style={{ width: 'auto', minHeight: 44, padding: '0 18px', fontSize: 'var(--fs-card-title)' }} onClick={() => s.go('stats')}><Icon name="insights" />Google stats</button>}
      />
      <Gap h={20} />
      <KeywordAdvice />
    </div>
  );
}
