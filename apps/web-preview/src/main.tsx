import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';
import PhoneNotice from './components/PhoneNotice';
import { isPhoneDevice } from './lib/device';
import './styles.css';
import './styles.motion.css';
import './styles.howto.css';

// The web app is for computers (owner, 28 Nov). A phone gets a page that points to the Android app instead.
createRoot(document.getElementById('root')!).render(<StrictMode>{isPhoneDevice() ? <PhoneNotice /> : <App />}</StrictMode>);
