import './index.css';
import { lazy, StrictMode, Suspense } from 'react';
import { createRoot } from 'react-dom/client';

// Three pages, no router: vercel.json serves index.html at /try and for anything that isn't a file.
const path = location.pathname.replace(/\/+$/, '');
const Page =
  path === ''
    ? lazy(() => import('./landing/Landing').then((m) => ({ default: m.Landing })))
    : path === '/try'
      ? lazy(() => import('./Try').then((m) => ({ default: m.Try })))
      : lazy(() => import('./NotFound').then((m) => ({ default: m.NotFound })));

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <Suspense>
      <Page />
    </Suspense>
  </StrictMode>,
);
