import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './styles/global.css';
import { startCloud } from './lib/cloud';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>
);

// Аккаунт: определить способы входа и восстановить синхронизацию.
void startCloud();

// Service worker — только в собранной версии, чтобы не мешать разработке.
if ('serviceWorker' in navigator && import.meta.env?.PROD) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('./sw.js').catch(() => { /* офлайн-режим недоступен — приложение работает и без него */ });
  });
}
