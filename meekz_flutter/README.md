# Meekz Flutter Backend Scaffold

Meekz is a Flutter + Firebase prototype for preliminary learning-related risk indicators among Malaysian early primary children aged 6 to 8.

This scaffold implements the backend-facing app layer:

- Firebase Authentication for adult users only.
- Cloud Firestore service classes for users, children, screening sessions, game results, risk classifications, and result summaries.
- Client-side rule-based classification isolated in `RiskClassificationService`.
- Template-based, non-diagnostic result summary generation.
- Firestore security rules for owner-only access and age/enum validation.

Meekz is not a diagnostic system. It does not diagnose dyslexia, dyscalculia, ADHD, or any learning disability.

For FYP1, Meekz used controlled template-based explanations only. In FYP2 an optional AI-written explanation is added through a Cloudflare Worker (`explanation_worker/`). The AI only explains the rule-based result; it never classifies, diagnoses or labels a child, and the app always falls back to the template explanation if the Worker is not configured, slow (8 s) or fails.

## Local Setup

Flutter, Dart, and Firebase CLI must be installed before running this project.

```powershell
cd meekz_flutter
flutter create . --platforms=android,ios
flutter pub get
flutterfire configure
flutter test
```

`flutter create .` fills in native platform folders that could not be generated in this workspace because the Flutter CLI is not currently installed. After `flutterfire configure`, initialize Firebase in the app using the generated `firebase_options.dart` if your platform setup requires explicit options.

## Firebase Rules

Deploy Firestore rules after reviewing the Firebase project:

```powershell
firebase deploy --only firestore:rules --project fyp1-80266
```

Always deploy with `--only firestore:rules`. The `functions/` folder is kept as the tested reference copy of the explanation logic and is **not** deployed (the project stays on the free Spark plan).

Test the rules locally first with the Firestore emulator (needs Java 21 or newer; this PC uses a portable JDK in `D:\tools\jdk-21` for this command only):

```powershell
firebase emulators:exec --only firestore --project demo-meekz "node --test test/functions_test/firestoreRules.test.js"
```

`demo-meekz` is a fake project, so the real database is never touched. Without a running emulator these 12 tests are skipped.

## AI Explanation Worker: Deployment

How it works: the app sends only `classificationId` and `language`, plus the signed-in user's Firebase ID token. The Worker checks the token, reads the classification from Firestore **as that user** (so the owner-only rules still decide access), asks OpenRouter for a short explanation, runs the safety filter, and returns the explanation with template referral guidance and disclaimer. It saves nothing; the app saves the summary as the owner.

Secrets: the OpenRouter key exists **only** as a Cloudflare Worker secret. Never put it in `wrangler.toml`, the app, a commit, or a chat. The model name (`OPENROUTER_MODEL`) and Firebase project (`FIREBASE_PROJECT_ID`) are plain settings in `explanation_worker/wrangler.toml`.

One-time setup (free Cloudflare account; run from `meekz_flutter\explanation_worker`):

```powershell
npm ci
npx wrangler login
npx wrangler secret put OPENROUTER_API_KEY
```

`secret put` asks for the key at a hidden prompt. Then deploy:

```powershell
npx wrangler deploy
```

It prints the Worker address, for example `https://meekz-explanation.<your-subdomain>.workers.dev`. That address is not secret. Build or run the app with it:

```powershell
flutter run --dart-define=MEEKZ_EXPLANATION_URL=https://meekz-explanation.<your-subdomain>.workers.dev
```

Without `MEEKZ_EXPLANATION_URL` (or with a non-`https` address) the app never calls the Worker and always uses the template explanation.

Checking it: start a **brand-new** screening session (a session that already has a summary does not call the Worker), then watch the Worker's logs with `npx wrangler tail` (look for `ai_attempt_finished` and its `fallbackReason`). In the Cloudflare dashboard, check the Worker's CPU time per request: the free plan allows 10 ms.

Local development: put the key in `explanation_worker\.dev.vars` (git-ignored, never commit it) as `OPENROUTER_API_KEY=...`, then run `npx wrangler dev`.

Tests (from `meekz_flutter`; run `npm ci` in `functions` first on a fresh clone):

```powershell
node --test "test/functions_test/*.test.js"
flutter test
flutter analyze
```
