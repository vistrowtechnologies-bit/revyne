// "What to upload?" guide. Every number and tip below is from COMPETITOR_STUDY.md,
// "Google's own photo and video rules" (Google Business Profile Help 6123536, 6103862, Maps policy 7411351).
import { Gap, Icon, Sheet } from '../ui';
import '../styles.photoguide.css';

const CATEGORIES: { name: string; min: string; tip: string }[] = [
  { name: 'Exterior', min: 'At least 3', tip: 'Shoot from each direction people approach, and at different times of day.' },
  { name: 'Interior', min: 'At least 3', tip: "Show a truthful view from a customer's position and capture the atmosphere." },
  { name: 'Product', min: 'At least 3', tip: 'Your most popular items, evenly lit.' },
  { name: 'At work', min: 'At least 3', tip: 'Your team providing different services.' },
  { name: 'Food and drink', min: 'At least 3', tip: 'Your most popular items, evenly lit.' },
  { name: 'Common areas', min: 'At least 1 each', tip: 'One photo for each common area.' },
  { name: 'Rooms', min: 'At least 3', tip: 'Cover all room types.' },
  { name: 'Team', min: 'At least 3', tip: 'Informal photos that show personalities.' },
];

const AVOID = [
  'Stock photos. Upload media you took at the place with a camera.',
  'Screenshots, GIFs and collages.',
  'Heavy filters or heavy editing. A filter is only fine if the photo still shows the place clearly and accurately.',
  'Added text or borders. Any text or graphics must be relevant to the place and not distracting.',
  'Identifiable people who have not agreed to be shown.',
  "Other people's images.",
  'The same photo uploaded again and again.',
  'Promotions, prices or sales calls for restricted goods such as alcohol, gambling, tobacco, guns, medical or financial products. A menu in the background is fine.',
];

export default function PhotoGuide({ onClose }: { onClose: () => void }) {
  return (
    <Sheet label="What to upload" onClose={onClose}>
      <h2 className="h-small">What to upload?</h2>
      <p className="pg-lead">Google's advice for business photos. Real photos, in focus and well lit, that show the place as it is.</p>
      <Gap h={14} />
      <ul className="pg-list">
        {CATEGORIES.map((c) => (
          <li key={c.name} className="pg-item">
            <div className="pg-item-head"><span>{c.name}</span><span className="pg-min">{c.min}</span></div>
            <p className="pg-tip">{c.tip}</p>
          </li>
        ))}
      </ul>
      <p className="pg-tip">Cover photo and logo: Google gives no tip beyond choosing what best represents your business. We found no size rule for a logo.</p>
      <Gap h={16} />
      <h3 className="h-small">Avoid</h3>
      <Gap h={8} />
      <ul className="pg-avoid">
        {AVOID.map((a) => <li key={a}><Icon name="block" /><span>{a}</span></li>)}
      </ul>
      <Gap h={16} />
      <p className="pg-tip">Photo files: JPG or PNG, 10 KB to 5 MB, at least 250 x 250 px. Google recommends 720 x 720 px.</p>
      <Gap h={12} />
      <div className="pg-note">
        <Icon name="info" /> Google, not RevYne, decides what goes live. It can take 24 to 48 hours. Google shows photos on Search and Maps only after your profile is verified, and low-quality photos may be removed.
      </div>
    </Sheet>
  );
}
