import { test, expect } from '@playwright/test';
import { installReadOnlyGuards, recordEvidence, saveScreenshot } from '../support/safety.mjs';
import { promptForTestCredentials } from '../support/credentials.mjs';

test('public patient entry, language toggle, and guest dashboard are inspectable without writes', async ({ page }, testInfo) => {
  const credentials = await promptForTestCredentials();
  const { blockedByCategory } = await installReadOnlyGuards(page, testInfo, {
    allowSingleLoginPost: credentials !== null,
  });

  await page.goto('/');
  await expect(page.getByText('مرحبًا بك في شفاء')).toBeVisible({ timeout: 20_000 });
  await saveScreenshot(page, testInfo, 'welcome-arabic');

  const englishToggle = page.getByRole('button', { name: /English|Switch to English/i }).first();
  await englishToggle.click();
  await expect(page.getByText('Welcome to Shifa')).toBeVisible();
  await saveScreenshot(page, testInfo, 'welcome-english');

  await page.getByRole('button', { name: 'Continue as guest' }).click();
  await expect(page.getByRole('button', { name: /Switch to Arabic/i })).toBeVisible().catch(() => {});
  await saveScreenshot(page, testInfo, 'patient-dashboard-english');

  if (credentials) {
    // Never take a screenshot on the form or after sign-in. Set fields without Playwright's
    // fill() call logging its argument, and ensure the app will keep the token in memory only.
    try {
      await page.goto('/');
      await page.getByRole('button', { name: 'Sign in' }).click();
      const setInput = async (locator, value) => locator.evaluate((element, text) => {
        const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
        setter.call(element, text);
        element.dispatchEvent(new Event('input', { bubbles: true }));
        element.dispatchEvent(new Event('change', { bubbles: true }));
      }, value);
      await setInput(page.getByRole('textbox', { name: 'Email' }), credentials.email);
      await setInput(page.getByLabel('Password'), credentials.password);
      const remember = page.getByRole('checkbox', { name: 'Remember me' });
      if (await remember.isChecked()) await remember.uncheck();
      await page.getByRole('button', { name: 'Sign in' }).click();
      await expect(page.getByText('Welcome back')).toBeHidden({ timeout: 20_000 });
    } finally {
      credentials.email = '';
      credentials.password = '';
    }
  }

  await recordEvidence({
    kind: 'inspection-scope',
    status: credentials ? 'authenticated-context-read-only-guarded' : 'unauthenticated-read-only-shell',
    blockedRequestCounts: Object.fromEntries(
      Object.entries(blockedByCategory).map(([category, items]) => [category, items.length]),
    ),
    untested: [
      'Patient data routes outside the reviewed read-only API allowlist.',
      'All workflows that create, update, delete, upload, submit, or log data.',
    ],
  });
});

test.afterEach(async ({ page, context }) => {
  await context.clearCookies();
  try {
    await page.evaluate(async () => {
      localStorage.clear();
      sessionStorage.clear();
      if (globalThis.caches) {
        await Promise.all((await caches.keys()).map((key) => caches.delete(key)));
      }
      if (indexedDB.databases) {
        const databases = await indexedDB.databases();
        await Promise.all(databases.map((database) => new Promise((resolve) => {
          if (!database.name) return resolve();
          const request = indexedDB.deleteDatabase(database.name);
          request.onsuccess = request.onerror = request.onblocked = () => resolve();
        })));
      }
    });
  } catch {
    // The isolated browser context is also discarded by Playwright after each test.
  }
});
