import { defineConfig } from '@playwright/test';

// npm run e2e: builds, serves the build, and runs e2e/ in the installed Chromium
export default defineConfig({
  testDir: 'e2e',
  fullyParallel: true,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? 'github' : 'list',
  webServer: {
    command: 'npx vite preview --port 4174 --strictPort',
    port: 4174,
    reuseExistingServer: !process.env.CI,
  },
  use: { baseURL: 'http://localhost:4174', trace: 'retain-on-failure' },
});
