import React from 'react';
import { createRoot } from 'react-dom/client';
import App from './App.jsx';
import InstallPage from './InstallPage.jsx';
import 'leaflet/dist/leaflet.css';
import './style.css';
import './CommandCenter.css';
import './cmrg-theme.css';

const page = window.location.pathname.replace(/\/+$/, '') === '/install'
  ? <InstallPage />
  : <App />;
createRoot(document.getElementById('root')).render(page);

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => navigator.serviceWorker.register('/sw.js'));
}