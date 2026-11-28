import { defineConfig } from '@playwright/test';
import os from 'node:os';
import path from 'node:path';

const evidenceDir = process.env.SHIFA_EVIDENCE_DIR ??
  path.join(os.tmpdir(), 'shifa-patient-inspection');

export default defineConfig({
  testDir: './tests',
  fullyParallel: false,
  forbidOnly: true,
  retries: 0,
  workers: 1,
  reporter: [['list']],
  outputDir: path.join(evidenceDir, 'playwright-output'),
  timeout: 45_000,
  use: {
    baseURL: process.env.SHIFA_BASE_URL ?? 'http://127.0.0.1:8081',
    browserName: 'chromium',
    headless: true,
    acceptDownloads: false,
    serviceWorkers: 'block',
    trace: 'off',
    video: 'off',
    screenshot: 'off',
    ignoreHTTPSErrors: false,
  },
  projects: [
    { name: 'desktop', use: { viewport: { width: 1440, height: 1000 } } },
    { name: 'tablet', use: { viewport: { width: 834, height: 1112 } } },
    { name: 'mobile', use: { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true } },
  ],
});
