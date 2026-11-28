# Shifa patient read-only browser inspection

This isolated Playwright harness targets a separately served Flutter Web app. It launches its own Chromium browser/context and does not attach to or read the existing Chrome profile.

## Safety behavior

- The network route guard permits only local app/API origins. All `PUT`, `PATCH`, and `DELETE` requests and every `POST` except one explicitly approved `POST /api/auth/login` are aborted. That exception is one use per isolated test context, requires an interactive exact-phrase opt-in, is restricted to the configured local API origin, and accepts only JSON with `email` and `password` fields. API `GET` and `HEAD` requests are allowlisted to reviewed catalog routes plus the read-only auth bootstrap (`/api/auth/providers`, `/api/auth/me`); other API GET/HEAD routes are blocked and recorded by category.
- Credentials are prompted in a TTY with input hidden; non-interactive runs skip login. They are never printed or written to evidence. The login form is not screenshotted; field values are set without Playwright fill-call logging. The app's “Remember me” option is unchecked so its token remains in memory. No Playwright storage state, trace, video, HAR, request body, response body, cookie, or authorization header is saved.
- Each test uses a fresh non-persistent Playwright context. Teardown clears cookies, local/session storage, Cache Storage, and IndexedDB before the context is discarded.
- Screenshots and sanitized diagnostics go to `%TEMP%\shifa-patient-inspection` by default. The harness never saves traces, videos, request bodies, cookies, or authorization headers.
- The current test can exercise the welcome page and guest dashboard. Login can be explicitly enabled at runtime, but patient data API routes remain blocked until their GET handlers are reviewed and allowlisted. Any feature action that could write data remains excluded.
- The allowlisted catalog GET handlers were located in the backend route declarations. Review handler implementations for side effects before broadening the allowlist.

## Static check

From this directory, run `npm run check`. It uses Node's syntax checker only and does not install dependencies or launch a browser.

## After separate approval

Start the backend only if the user separately approves launching it. Otherwise use an already-running API instance. Start the app with:

```powershell
Set-Location ..\shifa_app
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8081 --dart-define=API_BASE_URL=http://127.0.0.1:3000/api
```

Then, from `inspection`, install the pinned dependency and browser, and run the harness:

```powershell
npm ci
npx playwright install chromium
npm test
```

The browser inspection and dependency installation have not been performed. Authentication is available only through the one-use prompt described above; no write workflow is available.
