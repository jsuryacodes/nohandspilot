import { fileURLToPath } from 'node:url';
import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import type { ViteDevServer } from 'vite';
import { defineConfig } from 'vitest/config';

const repo = fileURLToPath(new URL('..', import.meta.url));
// Link previews need an absolute address: SITE_URL if set, else Vercel's production domain, else relative.
const vercel = process.env.VERCEL_PROJECT_PRODUCTION_URL;
const site = process.env.SITE_URL ?? (vercel ? `https://${vercel}` : '');

function serveV1({ middlewares }: Pick<ViteDevServer, 'middlewares'>) {
  middlewares.use((req, _res, next) => {
    if (/^\/v1(\/try)?\/?($|\?)/.test(req.url ?? '')) req.url = '/v1/index.html';
    next();
  });
}

export default defineConfig({
  plugins: [
    react(),
    tailwindcss(),
    { name: 'site-url', transformIndexHtml: (html) => html.replaceAll('%SITE%', site) },
    // vercel.json does this on Vercel: the winning version is a page of its own under /v1
    { name: 'v1', configureServer: serveV1, configurePreviewServer: serveV1 },
  ],
  // The site reads the app's own commands.json, so the two never drift apart.
  resolve: { alias: { '@commands': `${repo}commands/commands.json` } },
  server: { fs: { allow: [repo] } },
  test: { include: ['src/**/*.test.ts'] },
});
