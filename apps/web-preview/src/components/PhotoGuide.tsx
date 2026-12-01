// "What to upload?" guide. Every number and tip below is from COMPETITOR_STUDY.md,
// "Google's own photo and video rules" (Google Business Profile Help 6123536, 6103862, Maps policy 7411351).
import { Gap, Icon, Sheet } from '../ui';
import { t, useLang } from '../i18n';
import '../styles.photoguide.css';

const CATEGORIES: { id: string; min: 'photoGuide.min3' | 'photoGuide.min1each' }[] = [
  { id: 'exterior', min: 'photoGuide.min3' },
  { id: 'interior', min: 'photoGuide.min3' },
  { id: 'product', min: 'photoGuide.min3' },
  { id: 'atWork', min: 'photoGuide.min3' },
  { id: 'food', min: 'photoGuide.min3' },
  { id: 'common', min: 'photoGuide.min1each' },
  { id: 'rooms', min: 'photoGuide.min3' },
  { id: 'team', min: 'photoGuide.min3' },
];

const AVOID = [1, 2, 3, 4, 5, 6, 7, 8];

export default function PhotoGuide({ onClose }: { onClose: () => void }) {
  useLang();
  return (
    <Sheet label={t('photoGuide.label')} onClose={onClose}>
      <h2 className="h-small">{t('photos.guideButton')}</h2>
      <p className="pg-lead">{t('photoGuide.lead')}</p>
      <Gap h={14} />
      <ul className="pg-list">
        {CATEGORIES.map((c) => (
          <li key={c.id} className="pg-item">
            <div className="pg-item-head"><span>{t(`photoGuide.${c.id}.name`)}</span><span className="pg-min">{t(c.min)}</span></div>
            <p className="pg-tip">{t(`photoGuide.${c.id}.tip`)}</p>
          </li>
        ))}
      </ul>
      <p className="pg-tip">{t('photoGuide.coverLogo')}</p>
      <Gap h={16} />
      <h3 className="h-small">{t('photoGuide.avoid')}</h3>
      <Gap h={8} />
      <ul className="pg-avoid">
        {AVOID.map((a) => <li key={a}><Icon name="block" /><span>{t(`photoGuide.avoid.${a}`)}</span></li>)}
      </ul>
      <Gap h={16} />
      <p className="pg-tip">{t('photoGuide.files')}</p>
      <Gap h={12} />
      <div className="pg-note">
        <Icon name="info" /> {t('photoGuide.note')}
      </div>
    </Sheet>
  );
}
