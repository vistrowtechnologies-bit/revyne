// "Festival posts" settings: six religion toggles, all off until the owner picks.
import { Switch } from 'react-aria-components';
import { RELIGIONS, useFestivalReligions } from '../lib/festivalReligions';
import { Gap } from '../ui';

export function FestivalToggles() {
  const [on, save] = useFestivalReligions();
  return (
    <>
      <div className="muted" style={{ fontSize: 'var(--fs-body)' }}>
        RevYne suggests a greeting draft before each festival you choose. You edit it and confirm every post; nothing is posted automatically.
      </div>
      <Gap h={8} />
      {RELIGIONS.map(([k, label]) => (
        <div key={k} className="row" style={{ gap: 12, minHeight: 46 }}>
          <span style={{ flex: 1, fontWeight: 700, fontSize: 'var(--fs-card-title)' }}>{label}</span>
          <Switch className="switch-wrap" aria-label={`${label} festivals`} isSelected={on.includes(k)} onChange={(v) => save(v ? [...on, k] : on.filter((x) => x !== k))}>
            {({ isSelected }) => <span className={`switch${isSelected ? ' on' : ''}`} />}
          </Switch>
        </div>
      ))}
    </>
  );
}
