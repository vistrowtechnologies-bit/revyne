// Sample-data mode: renders the real app shell with made-up data and no sign-in or backend.
// Open http://localhost:5175/demo.html in dev. Saving, posting and uploading are not wired to anything.
import { createRoot } from 'react-dom/client';
import { BusinessContext, SessionContext, StoreProvider } from '../store';
import { Shell } from '../App';
import { demoBusiness, demoSession, primeDemoData } from './sampleData';
import '../styles.css';
import '../styles.motion.css';
import '../styles.howto.css';

primeDemoData();
createRoot(document.getElementById('root')!).render(
  <SessionContext.Provider value={demoSession}>
    <BusinessContext.Provider value={demoBusiness}>
      <StoreProvider>
        <div style={{ position: 'fixed', right: 8, bottom: 8, zIndex: 200, padding: '4px 10px', borderRadius: 999, background: '#16112E', color: '#fff', fontSize: 11, fontWeight: 700, opacity: 0.85, pointerEvents: 'none' }}>SAMPLE DATA</div>
        <Shell />
      </StoreProvider>
    </BusinessContext.Provider>
  </SessionContext.Provider>,
);
