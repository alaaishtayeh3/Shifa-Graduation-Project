# Shifa Work Summary

## Project Overview

Shifa is a Flutter patient-facing application backed by an existing Node.js REST API. This update improves patient navigation and medicine browsing, adds an in-memory shopping cart and cart comparison presentation, and connects the account and login screens to the existing authentication API. No backend routes or database schema were changed as part of this work.

## Frontend Changes Completed

- Updated the patient shell and navigation routes so patient pages, the cart, and the account page open within the Flutter application.
- Improved the patient home and medicine browsing/comparison flows while retaining the existing green-and-white Shifa styling.
- Added a cart badge that reflects cart quantities and connects medicine offers to the cart.
- Added a standalone cart design preview route for development. It is not the application's normal initial route and uses explicitly isolated preview data.
- Added local launch scripts for Flutter Web in the current development environment.

## Shopping Cart Implementation and Behavior

- `CartStore` is a shared, in-memory store for the lifetime of the running app. Cart contents are **not persisted** across reloads, restarts, or devices and are not stored on the backend.
- An available medicine offer can be added from the price comparison screen. Adding the same medicine from the same pharmacy increments its quantity; offers from different pharmacies remain separate lines.
- The cart groups lines by pharmacy and displays quantity controls, removal, pharmacy subtotals, and a total of listed medicine prices. Unavailable offers cannot be added.
- Prices are snapshots of the offer at the time it was added. They can become outdated. The displayed total excludes delivery fees and does not confirm or submit an order.
- The design preview uses isolated, explicitly preview-only sample data. The normal application cart does not seed itself with sample items.
- The cart comparison screen is presentation-level work. A backend endpoint for comparing a complete basket and current pharmacy stock/prices is not available in the existing API, so the screen does not claim to provide a live, authoritative cross-pharmacy order comparison.

## Account and Login Integration Status

- Flutter login submits credentials to the existing `POST /api/auth/login` route. The password is sent for authentication and is not saved by Flutter.
- The returned JWT is stored using `flutter_secure_storage`; account details are then loaded from the existing authenticated `GET /api/auth/me` route. On startup, a saved token is revalidated against `/me`; rejected or expired tokens are cleared. Logout deletes the locally stored token.
- Automated Flutter tests with a fake API/storage implementation cover the successful session flow, profile publication, restoration, logout, and clearing a rejected token after expiry. **These tests do not prove a successful login against a real backend account.** No valid test credentials were available for a live successful login. Live checks with invalid credentials/token returned HTTP 401.
- The existing user response provides name, email, and role. The current user schema/API does not provide phone or city, so these are not presented as real profile data.
- Editing profile data, orders, prescriptions, delivery addresses, and settings remain incomplete and are not activated by this update.
- On Web, `flutter_secure_storage` uses its Web implementation, which the package documents as experimental. Browser storage is tied to the browser and origin, and requires a secure context (localhost during development or HTTPS in deployment). Production deployment should review the package's Web security guidance and configure HTTPS/security headers.

## Backend/API Connection Fixes

- Flutter Web defaults to `http://127.0.0.1:3000/api`; Android emulator requests use the host alias `http://10.0.2.2:3000/api`. The existing API base URL override remains available.
- The API client now has explicit login and authenticated current-user requests and retains HTTP status codes for auth/session handling.
- The existing Node API uses JWTs with a seven-day expiry. The auth middleware validates bearer tokens; `/api/auth/me` uses that middleware. Existing CORS middleware is enabled in the API application.
- No API paths, backend implementation, database schema, or user records were changed for this work.

## Files Changed and Their Purposes

### Flutter application and tests

- `shifa_app/lib/app/app_router.dart`, `shifa_app/lib/app/app_routes.dart` — cart, comparison, account, and preview route registration.
- `shifa_app/lib/main.dart` — session restoration during app startup and the existing opt-in preview route selection.
- `shifa_app/lib/widgets/navigation/patient_shell.dart` — patient navigation destinations and responsive navigation behavior.
- `shifa_app/lib/screens/patient/home_screen.dart` — patient home cart navigation/badge and responsive area picker presentation.
- `shifa_app/lib/screens/patient/medicines_screen.dart`, `shifa_app/lib/screens/patient/medicine_comparison_screen.dart` — medicine API/search presentation and adding available offers to the cart.
- `shifa_app/lib/screens/patient/cart_screen.dart`, `shifa_app/lib/screens/patient/cart_comparison_screen.dart`, `shifa_app/lib/screens/patient/cart_preview_screen.dart` — cart management, comparison presentation, and isolated design preview.
- `shifa_app/lib/screens/patient/account_screen.dart`, `shifa_app/lib/screens/patient/login_screen.dart` — account display, login form, and logout interaction.
- `shifa_app/lib/models/cart_item.dart`, `shifa_app/lib/models/user_profile.dart` — cart-line, user, and login-response models.
- `shifa_app/lib/services/cart_store.dart`, `shifa_app/lib/services/auth_session.dart`, `shifa_app/lib/services/api_client.dart` — in-memory cart, session/token lifecycle, and HTTP requests.
- `shifa_app/lib/screens/patient/medicine_donation_screen.dart` — existing one-line local change retained with the other patient UI work.
- `shifa_app/pubspec.yaml`, `shifa_app/pubspec.lock` — secure-storage dependency declaration and lockfile.
- `shifa_app/test/auth_session_test.dart`, `shifa_app/test/patient_account_screen_test.dart`, `shifa_app/test/cart_store_test.dart`, `shifa_app/test/cart_screen_test.dart` — automated tests for session/account/cart behaviors.
- `shifa_app/Run-Shifa.bat`, `shifa_app/Preview-Shifa-Cart.bat` — local Flutter Web launch helpers for the configured development environment.

### Documentation

- `docs/cart-comparison-backend-requirements.md` — documents the currently missing backend contract needed for authoritative whole-cart comparison.
- `docs/WORK_SUMMARY.md` — this work summary.

## Tests and Actual Results

The following commands were run from `shifa_app` using the installed Flutter SDK:

- `flutter analyze --no-pub` — passed; no issues found.
- `flutter test --no-pub test/auth_session_test.dart test/patient_account_screen_test.dart test/cart_store_test.dart test/cart_screen_test.dart` — passed; 12 tests passed.
- Flutter Web was launched in Chrome using `Run-Shifa.bat` and the app completed a hot restart. The automated auth success flow used fakes; a successful live login with a real account was not verified.

## Features Still Incomplete

- Cart persistence and server-side cart/order submission.
- A backend-supported, authoritative complete-cart comparison with current stock, consistent currencies/units, and current prices.
- Actual order placement and delivery-fee calculation.
- Profile editing and live phone/city data, if the backend later provides them.
- Orders, prescriptions, delivery-address management, and account settings/language switching.
- Successful end-to-end login verification against a valid real backend account.

## Running Locally

1. Start the existing backend from the `backend` directory with `npm start` (Node.js 18 or newer). The backend's local environment configuration and database must already be set up. Do not run seed/admin scripts unless separately intended.
2. From the repository root on the configured Windows development machine, run `shifa_app\Run-Shifa.bat`. It runs the Flutter Web app in Chrome and uses the default Web API URL `http://127.0.0.1:3000/api`.
3. For a normal browser session, navigate to the patient account/login page and use an existing backend account. The cart preview is an explicitly isolated design preview; it is not a persisted or live cart.

`Run-Shifa.bat` currently refers to the Flutter SDK location used by the development machine. On another machine, use its Flutter SDK/`flutter` command or adjust the local launch helper to that SDK path.
