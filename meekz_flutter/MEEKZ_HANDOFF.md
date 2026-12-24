# Meekz: Handoff for Claude Code

Written 16 December 2026 from a long planning-and-build conversation in Claude chat. The user (Giddy) will continue the work with you in Claude Code. Read this whole file, then read `AGENTS.md` in the repo (it is authoritative and overrides anything here if they conflict), then follow section 12.

## 0b. Status update (22 December 2026, Claude Code): AI explains each domain — read this first

Branch **`feature/domain-explanations`** (same worktree, `D:\studies related\Meekz\meekz_complete\meekz_flutter`), started from `feature/app-completion` at e161377. **Not pushed, not merged.** The Worker changes are **not deployed** (deploy only after the user says yes to the deploy plan). No Firestore rules change is needed.

**Why:** the 22 Dec phone report showed a template explanation. Cause: the debug APK built on 21 Dec had no `--dart-define=MEEKZ_EXPLANATION_URL`, so the app never called the Worker and fell back to its template. The user then decided: the AI explains the full result, per domain, from how the child actually answered; **no template explanations**.

**What changed:**
- AGENTS.md (3 lines, approved): templates stay for the referral guidance prompts and the disclaimer; `functions/templates/` is not removed; on AI failure the report shows the indicators, referral guidance prompts, disclaimer, "Explanation unavailable" and "Try again".
- Go/no-go saves its 30-trial detail (`gameDesign: go_no_go_v1`, hits, missed stars, no-go taps, fast taps, per-trial picture/tapped/time). Scoring is unchanged.
- Provisional threshold `slowAnswerMs = 5000` (NOT VALIDATED) in `lib/game_content/provisional_thresholds.dart`; the Worker's frozen copy (`explanation_worker/src/provisionalThresholds.js`) is checked against the Dart values by a test.
- Worker: the app now also sends `sessionId`. The Worker reads the classification and the session's gameResults in parallel with the user's own token, builds per-domain counts (`domainData.js`: items, correct, incorrect, skipped, slow answers, long pauses, average and median seconds, answers before the prompt ended, repeated pairs; for attention: stars shown, tapped and missed, moons and clouds tapped, taps faster than 0.2 s, first-half and second-half average). No name, age, IDs or dates. The model returns JSON `{literacy, numeracy, attention}`, which must pass 8 checks (`domainExplain.js`): json, format, incomplete, language, length (en/ms under 120 words in total; zh under 240 characters), unsafe (safety filter on each section), invented_number (each number must be in that domain's data), indicator_mismatch. The AI is called for every reliability flag, including invalid and inconclusive. On any failure the Worker answers 503 `explanation-unavailable`; the log line `ai_attempt_finished` records only ok, the failed check, the domain and the time taken.
- App: `AiExplanationClient` reads the three `sections`, accepts only "ai". `ResultSummaryService.generateAiSummary` saves only a valid AI answer under the fixed ID `ai_<classificationId>` (with `domainExplanations` and `classificationId`), so retries never duplicate or call the Worker twice. `getAiSummary` ignores template and rule-based summaries (they are replaced by a new AI request) and AI summaries for an earlier classification; older AI summaries with one explanation are shown as they are.
- Report: the indicators show at once; "What the results suggest" then shows a heading and the AI section per domain, with a spinner while waiting. On failure or after 8 s: "Explanation unavailable" and "Try again". "Recommended next steps" is now "Referral guidance prompts" (local template text), always shown with the disclaimer. New strings are in `ReportText` in en, ms and zh; ms and zh are DRAFT, and the zh heading for "attention-related task behaviour" (注意力相关的任务行为) is DRAFT pending the Chinese-language teacher's review.
- `explanation_worker/tools/compareDomainExplanations.js` (new folder, approved; dev only, never deployed): runs 4 scenarios × 3 languages = 12 cases per model through the real prompt and checks, and writes a markdown report. The user runs it with their own key; it has not been run yet.

**Kept on purpose:** `explain.js` and `functions/` (parity tests); `functions/templates/`; the old Dart template-explanation methods (marked NOT USED). These Dart methods are deleted in their own commit only after the phone test passes.

**Results (22 Dec):** see `REPORT_FACTS.md` section 7.

**Open items, in order:** the user runs the model comparison (if luna passes fewer than 12 of 12, stop and decide with the user; no check may be loosened without approval); the user approves the Worker deploy plan and deploys; phone test with the new APK; delete the unused Dart template code; then merge decisions. Still open from 21 Dec: privacy text approval, delete-rules deploy, phone test.

## 0a. Status update (21 December 2026, Claude Code): app completion

Branch **`feature/app-completion`** (worktree `D:\studies related\Meekz\meekz_complete\meekz_flutter`), started from `feature/tap-target-games` at 862bdf4. Pushed to GitHub as a backup only. **Not merged into `develop`**: the user merges only after the phone test passes. Firestore rule changes on this branch are **not deployed** yet (deploy only with the user's approval, then the phone test).

**What it adds (functionality only; UI polish comes later):**
- **Sessions (Phase A):** one classification per session, made when all three activities are saved (or on "End early", which needs at least one); no Redo; a saved game result is the source of truth for "done"; a game result is never saved twice on retry; the report and games use the session's language (the child's preferred language); a confirmation by the adult before each new screening; Resume or Discard an unfinished screening; an "Incomplete screening" notice on reports ended early; the back button asks before leaving a game.
- **History (Phase 3, 2):** a child's screen (tap the card) with "Last screened: [date]. Start a new screening", the screening history (completed, ended early, not finished, discarded), past reports, and "Compare two screenings" (neutral "changed from a to b" / "stayed a" lines, referral guidance prompts from the later screening, disclaimer).
- **Deletion (Phase 1):** "More options" on the child's screen: Move to Recycle Bin (kept, restorable for 30 days) and Delete permanently (the child plus all screeningSessions, gameResults, riskClassifications, resultSummaries; cannot be undone). Confirmations name the child. Client-side batches of at most 450; the child is marked `deletionPending` first and deleted last, so an interrupted deletion can always be finished (from the Recycle Bin, which also deletes profiles 30 days after they were binned).
- **Account and consent (Phase 4):** Account screen (edit name and role, password reset email, consent status, withdraw consent with an option to delete all data, give consent again after ticking the statement, privacy page, sign out, delete account and all data after re-entering the password). Withdrawn consent blocks starting, resuming and playing screenings; saved results stay viewable. A missing profile sends the adult to the consent screen (consent is never recorded automatically). Privacy and about page (readable signed out). "Forgot password?" on sign-in.
- **Finishing (Phase 5):** "counsellor" in the English Dart template; calm error messages everywhere with "Try again"; spinners explain a slow connection after 8 seconds (saves say Meekz finishes by itself, so the adult does not start twice); disclaimer on every screen that shows indicators; a calm "page not found".

**Firestore rules on this branch (not deployed):** `allow delete: if isOwner(resource.data.userId)` on children, screeningSessions, gameResults, riskClassifications and resultSummaries; `allow delete: if isOwner(userId)` on users. Everything else unchanged (gameResults still cannot be edited). No index changes. Emulator: 30/30 rules tests pass (`demo-meekz`). Deploy command (user, after approval): `firebase deploy --only firestore:rules,firestore:indexes --project fyp1-80266`.

**Decisions recorded (21 Dec):** B1 one classification per session (only `getClassificationForSession` in `lib/classification/` changed, to read newest first; scoring untouched); B2 Redo removed; B3 child's preferred language for games and report; B5 missing profile → consent screen; B10 per-session confirmation; tests use hand-written fakes (no new packages) in the new `test/app_test/` folder (line added to AGENTS.md); "Screen again" shows the last date only, no rescreen-interval advice; withdraw consent blocks new screenings and offers to delete all data; export: not now; old test data: clear later with the new delete feature.

**Limitations (documented, approved for the prototype):**
- The 30-day Recycle Bin clean-up runs in the app when the Recycle Bin is opened, not on a server schedule (Spark plan: no Cloud Functions).
- Consent is enforced in the app only, not in the Firestore rules.
- Deletion runs on the phone; if it stops half-way, the marked profile stays until the adult opens the Recycle Bin or presses Delete permanently again.
- Offline, Firestore holds saves until the connection returns; the app explains this rather than failing.
- If account deletion stops after the profile is removed but before the sign-in is deleted, signing in again shows the consent screen; "Delete account" can then be repeated.
- New user-facing text is English only (UI localisation not done). It is kept in one place per screen: `AccountText`, `AssessmentText`, `ChildDeletionText`, `ChildDetailText`, `CompareText`, `ConsentGateText`, `ConsentText`, `DashboardText`, `DeletionText`, `ErrorText`, `ForgotPasswordText`, `GameText`, `LoadingText`, `PrivacyText`, `ProgressText`, `ReportText`, `StartScreeningText`.

**Results (21 Dec):** `flutter test` 475 passed (baseline 352); `flutter analyze` 33 infos, all the `material.dart` deprecation notice (19 before; one per new file that imports material); Node 106 passed, 0 failed, 30 skipped (the rules tests, which need the emulator); rules tests in the emulator 30/30; debug APK builds. Each phase was mutation-checked (deliberately broken code made the tests fail).

**Open items:** the user approves the privacy page text; rules deploy (user); phone test (user); then merge into `develop` (only after the user reports the phone test passed); UI design and localisation; `ms` and `zh` text review.

## 0. Status update (17 December 2026, Claude Code)

**Change of plan:** the user is **not** upgrading Firebase to Blaze. Cloud Functions are not deployed. The AI explanation moved to a **Cloudflare Worker** (free plan) in `explanation_worker/`. Sections 4 and 7 below are **superseded** by sections 4b and 7b. `AGENTS.md` was updated (approved lines only) to route AI calls through the Worker.

All work is on the `develop` branch (pushed to GitHub as a backup; `main` untouched at `b3c2049`):

| Commit | What |
|---|---|
| 1f17db6 | Worker scaffold; wrangler 4.174.0 pinned (devDependency in `explanation_worker/` only) |
| c081191 | Validation, prompt and OpenRouter helpers copied from `functions/index.js` (require→import, HttpsError→ExplainError only); safety filter and templates imported, not copied; parity tests |
| 6fc5856 | Firebase ID token verification with Web Crypto (RS256, issuer, audience `fyp1-80266`, expiry) |
| aa7943f | Worker handler; reads Firestore through the REST API with the **user's** ID token |
| 6335bcc | AGENTS.md: AI calls go through the Worker; key is a Worker secret |
| 047a754 | App calls the Worker with `dart:io` HttpClient (no new package) and saves the summary as the owner |
| 0410e2e | Replaced an obsolete Node region test |
| 712c8b8 | `firestore.rules`: owner may **create** a `resultSummaries` doc with `generatedBy: 'ai'`; 12 emulator tests (**not deployed**) |
| 92f9a01, 8ade39b, 622dcfb, 805de10 | `lib/game_content/`: item banks (ms, zh marked DRAFT), option shuffling, repeated-pair scheduler (explicit pair IDs), provisional thresholds, question-item random flag, go/no-go logic. **Not wired into `game_screen.dart`.** |
| 890d394 | Docs: this file, README deployment section, `.env.example` notes |
| c2fce43 | Android build: Gradle 8.14 → 9.5.0, AGP 8.11.1 → 9.3.1, Kotlin plugin 2.2.20 → 2.4.20 (matching Flutter 3.50.2's own template); `kotlinOptions` → `kotlin { compilerOptions }`; `gradle.properties` keeps `android.newDsl=false` and `android.builtInKotlin=false` |
| 5e99dd3 | **`cloud_functions` removed early** (19 Dec), before the end-to-end test, because its exact pin broke app start-up (see "Start-up fix" below) |

**Deployed (18–19 Dec, with the user's approval):** Firestore rules (`firebase deploy --only firestore:rules --project fyp1-80266`, exit 0) and the Worker `meekz-explanation` at `https://meekz-explanation.gideonazriel17.workers.dev` (`npx wrangler deploy`, exit 0; secret `OPENROUTER_API_KEY` set by the user, only its name was ever listed). Live safety check: POST with no token, a made-up token, or an unsigned token-shaped fake → 401; GET → 405.

**Start-up fix (19 Dec, commit 5e99dd3).** On a Samsung Galaxy A26 (Android 16) the app stayed on the Flutter splash: `Firebase.initializeApp` threw `PlatformException(channel-error, Unable to establish connection on channel)`. Diagnosis (not Gradle/AGP): `firebase_core` and `google-services` worked natively (`FirebaseInitProvider: FirebaseApp initialization successful`), and the registrant and plugin classes were all in the APK. The cause was a broken package pair: the exact pin `cloud_functions: 5.3.4` (added in d01928d, 13 Dec) made pub downgrade to `firebase_core` 3.15.0 with `firebase_core_platform_interface` 5.4.2. The Dart side calls `dev.flutter.pigeon.FirebaseCoreHostApi.initializeCore`, but the Android code in `firebase_core` 3.15.0 listens on `dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore`, so nothing answered. Nothing imported `cloud_functions` any more, so it was removed early (instead of after the end-to-end test, as first planned), and pub went back to the set used before 13 Dec, inside the existing pubspec ranges: `firebase_core` 3.15.2, `firebase_core_platform_interface` 6.0.3, `cloud_firestore` 5.6.12, `firebase_auth` 5.7.0. After the change: `flutter test` 190 passed, `flutter analyze` 11 infos (unchanged), Node tests 106 passed and 12 skipped. On the A26 (debug APK with the Worker URL, wireless debugging, cold start) the app now reaches the Sign In screen, with no channel error in logcat. **The feature branches (`feature/go-no-go-screen`, `feature/game-wiring`, `feature/audio-prep`) were built on the old lock file and still have the broken set until `develop` is merged into each.**

**Verified by running:** Node tests 106 pass (12 rules tests skip without an emulator); the 12 rules tests pass in the Firestore emulator (and the old rule fails exactly the new `'ai'` test); `flutter test` and `flutter analyze` (see the overnight log for counts); `wrangler deploy --dry-run` bundles (32 KiB, no secrets); local CPU estimate about 1 ms per request.

**Not verified:** real Google tokens, real Firestore over REST, real OpenRouter, Cloudflare's own CPU figure, the deployed rules in use, and a full screening session on a device.

**Android build: fixed (17 Dec, commit c2fce43).** Flutter 3.50.2 requires Gradle 9.3.1+ and AGP 9.x; the project was on Gradle 8.14 and AGP 8.11.1, so the build failed. With the user's approval the project now uses Gradle 9.5.0, AGP 9.3.1 and Kotlin plugin 2.4.20, and both `flutter build apk --debug` and `flutter build apk --release` succeed (run with `GRADLE_USER_HOME=D:\GradleCache`; release APK 52.2 MB, 17 Dec). The release build is still signed with the **debug key** (see `android/app/build.gradle.kts`), so it is fine for testing on phones but not for the Play Store. The build prints a warning that the app and `shared_preferences_android` still apply the Kotlin Gradle Plugin; future Flutter versions will require "built-in Kotlin" (later task; a plugin upgrade needs the user's permission). (An earlier "stuck" build was a slow 224 MB Gradle download into `D:\GradleCache` that got cut off; the zip was replaced with the verified copy from `%USERPROFILE%\.gradle`.)

**Tools on this PC:** Firebase CLI 15.40.0 (global npm). Java 21 (portable Temurin, SHA-256 checked) in `D:\tools\jdk-21`, used only inside the emulator command; system Java is 8 and Android Studio's is 17. `GRADLE_USER_HOME=D:\GradleCache`.

## 1. Working agreement with the user

- The user is a final-year student. He has asked for step-by-step work and for **every step to be explained** (what it is and why), not bare commands. He said he felt he was "following blindly" before, so explain first, act second.
- He uses **Windows Command Prompt (cmd)**, not PowerShell. Give commands one at a time in separate code blocks, using `cd /d "..."` and backslash paths.
- British/Malaysian spelling everywhere (for example "counsellor", "colour", "localise").
- **Ask before** creating files or folders outside the structure in `AGENTS.md`, adding or upgrading any dependency, or changing anything in `lib/classification/`. Treat `functions/safety/safetyFilter.js` as protected: change it only on explicit instruction.
- Never print, log, commit or ask him to paste an API key. Do not stage `.env.*` or `.secret.local` files.
- State clearly what you verified (ran) and what you did not. Never claim a test passed unless you ran it.
- One month remains for **everything**: system, UAT and report (about mid-January 2027). Keep scope lean.

## 2. The project

**Meekz** is a Flutter and Firebase Android app for his Bachelor of Computer Science (Hons) final year project at University of Technology Sarawak (supervisor: Sir Abdul Wahab; examiner: Dr Siew Ping Yiiong). It is a **non-diagnostic, gamified, multilingual (Bahasa Melayu `ms`, English `en`, Mandarin `zh`) screening prototype** that gives preliminary learning-related risk indicators for Malaysian children aged 6 to 8, reached through a school, teacher, parent pathway. FYP1 covered the core build and documentation. FYP2 covers deployment, Cloud Functions and full UAT.

**Locked terminology (use exactly; no synonyms anywhere in app or report):**
- Risk indicators: `low`, `moderate`, `high`, `inconclusive` only. Never "medium".
- Reliability flags (internal): `valid`, `caution`, `invalid`, displayed as Reliable, Review needed, Incomplete.
- Three domains: literacy-related, numeracy-related, attention-related **task-behaviour**.
- User-facing output is called "referral guidance prompts", never "recommendations" (the Firestore field is still `recommendationText`).
- AI boundary: the AI component explains rule-based output in non-diagnostic language only. It never classifies, diagnoses or labels a child.
- Never use diagnostic wording ("diagnosed", "has dyslexia", "detected", and so on); the safety filter enforces this.

## 3. Repository and environment

- Repo: https://github.com/gideonazriel17-clipfarming/meekz_app.git. The Flutter app is in `meekz_flutter/`.
- Local path: `D:\studies related\Meekz\meekz_app\meekz_flutter`.
- Firebase project `fyp1-80266` (`.firebaserc` default). Android app `com.meekz.app` (a second, unused registration `com.example.meekz_flutter_app` exists). Firebase options exist for **Android only**, so the app does not run on Chrome or Windows desktop.
- Firestore is in **asia-southeast1**. Collections: `users`, `children`, `screeningSessions`, `gameResults`, `riskClassifications`, `resultSummaries`. Security rules are owner-only, `allow delete: if false` everywhere.
- Flutter stack: Riverpod, go_router, firebase_core 3.15.2, cloud_firestore 5.6.12, firebase_auth 5.7.0 (an older FlutterFire generation; do not upgrade without asking). `cloud_functions` was removed on 19 Dec (commit 5e99dd3); never pin a FlutterFire package to an exact version, because pub then downgrades the others to whatever fits, which produced a broken `firebase_core` pair.
- Functions: Node 24 (`engines`), firebase-admin 13.10.0, firebase-functions 7.4.0. Tests use Node's built-in runner.
- Branches: `main` is the last known-good state (commit `b3c2049` at the time of writing). The plan is to do new work on a `develop` branch and merge to `main` at stable milestones. Check whether `develop` exists yet.
- Git hygiene: these local changes are **deliberately uncommitted; leave them out of commits** unless the user decides otherwise: `analysis_options.yaml` (an analyzer exclude list of unknown origin) and generated `linux/`, `macos/`, `windows/` plugin files. Stage specific files, never `git add .`. Windows line-ending warnings are harmless.

## 4b. Architecture of the AI explanation feature (Cloudflare Worker; per-domain version since 22 Dec 2026, see 0b)

The diagram below is the version deployed on 21 Dec. On `feature/domain-explanations` the app also sends `sessionId`, the Worker reads the session's gameResults too, the AI is called for every result, the answer has three `sections`, and there is no template fallback: a failure is a 503 and the report shows "Explanation unavailable" and "Try again".

```
App --POST {classificationId, language} + Authorization: Bearer <Firebase ID token>--> Worker
  1. verifies the ID token itself (Google's public keys, RS256; issuer, audience fyp1-80266, expiry); no service-account key exists anywhere
  2. reads riskClassifications/{id} from the Firestore REST API using the USER'S token, so owner-only rules decide access (missing or foreign -> 404)
  3. same logic as the old function: 6 s AI timeout, data_collection deny, cut-off answers rejected, AI skipped for invalid reliability or inconclusive, safety filter, template fallback on any failure
  4. returns {generatedBy: 'ai'|'template', explanationText, recommendationText, disclaimer}; it writes NOTHING
App re-checks the AI text with the Dart safety filter and writes resultSummaries as the owner.
If the Worker is not configured (no --dart-define=MEEKZ_EXPLANATION_URL), slow (8 s) or fails, the app builds the template summary locally.
```

Secrets: `OPENROUTER_API_KEY` exists only as a Cloudflare Worker secret (`npx wrangler secret put`, hidden prompt). `OPENROUTER_MODEL = "openai/gpt-6-luna"` and `FIREBASE_PROJECT_ID = "fyp1-80266"` are plain `[vars]` in `explanation_worker/wrangler.toml`. Local dev uses `explanation_worker/.dev.vars` (git-ignored).

Known limitations (for Chapter 5): the `ai` label is written by the client, so Firestore cannot prove the text came from the Worker (a user could only mislabel their own data; the label is never displayed); any signed-up user could call the Worker repeatedly (the OpenRouter key's credit limit caps cost; no rate limiting); `functions/` stays undeployed as the tested reference copy.

## 4. Architecture of the AI explanation feature (SUPERSEDED by 4b: Cloud Functions are not deployed)

```
App --(classificationId + language only)--> Cloud Function generateExplanation (asia-southeast1)
  1. requires a signed-in user who owns the classification
  2. reads riskClassifications/{id} server-side
  3. asks the AI via OpenRouter for a 2-4 sentence explanation (indicator levels + plain observations only; no IDs)
  4. validates the text; on any problem uses the template text
  5. saves resultSummaries/{id} (generatedBy 'ai' or 'template') and returns it
App reads the saved summary. If the call fails or exceeds 8 s, the app builds the template summary locally.
```

Principles: scoring stays deterministic and rule-based (`RiskClassificationService`, unchanged); the AI writes only the explanation; referral guidance and disclaimer always come from templates; fail safe to templates; the server is the gatekeeper.

## 5. What has been built (all pushed to `main`)

| Commit | Message |
|---|---|
| e47ff15 | feat(functions): safety filter and fallback templates |
| 16f6983 | feat(functions): generateExplanation callable |
| d01928d | feat(app): call generateExplanation with template fallback |
| 0d604ad | chore(functions): update dependencies within semver ranges |
| 60dff9b | feat(functions): model comparison tool for choosing the AI model |
| 193d2e6 | fix(functions): reject cut-off AI answers; list failed cases in report |
| b3c2049 | feat: deploy generateExplanation in asia-southeast1, matching Firestore |

Key files:
- `functions/index.js`: callable `generateExplanation` (30 s limit, max 10 instances). Secret `OPENROUTER_API_KEY`; string param `OPENROUTER_MODEL` (no default). AI timeout 6 s. Request: temperature 0.3, max_tokens 600, `provider: {data_collection: 'deny'}`. Input `classificationId` (`^[A-Za-z0-9_-]{1,128}$`) and `language` (en, ms, zh; default en). Missing or foreign classification returns `not-found`; corrupt data returns `failed-precondition`. AI is skipped when reliability is `invalid` or overall is `inconclusive`. AI output must be the right language, 8 to 130 words (15 to 260 characters for zh), plain text, no links, end in sentence punctuation, not flagged `finish_reason: length`, and pass the safety filter. Any failure falls back to the template.
- `functions/safety/safetyFilter.js`: `isSafe(text)`; forbidden terms in en, ms, zh (simplified and traditional); "not a diagnosis" (and ms/zh equivalents) is the only exemption; fails closed.
- `functions/templates/en.js`, `ms.js`, `zh.js`: keys `low`, `moderate`, `high`, `inconclusive`, `caution` for explanation and referral guidance, plus a disclaimer. The ms and zh texts need native-speaker review.
- `functions/tools/compareModels.js`: dev-only model comparison (excluded from deploy via `firebase.json`).
- `lib/services/ai_explanation_client.dart`: calls the function in region `asia-southeast1` with an 8 s timeout, sending only `classificationId` and `language`; every failure becomes `MeekzException`.
- `lib/services/result_summary_service.dart`: new `generateSummary()` tries AI then falls back to existing `generateTemplateSummary()`. `report_screen.dart` calls `generateSummary`.
- `lib/models/app_enums.dart`: `SummaryGenerator.ai` stored as `'ai'`.
- `firestore.rules`: one added condition so the client cannot edit a summary with `generatedBy == 'ai'` (**written but not deployed and not emulator-tested**).
- `firebase.json`: `functions` section added. `.env.example` and `.gitignore` updated for secrets.
- Tests: 57 Node tests in `test/functions_test/*.test.js` and 12 Dart tests in `test/functions_test/ai_explanation_client_test.dart`, plus the existing classification tests.

Model selection: four models were compared with the production prompt and checks (`comparison.md`, `comparison2.md`, kept locally by the user, not committed). **Chosen: `openai/gpt-6-luna`** (12/12 in both runs, median about 2 s), with `anthropic/claude-haiku-5.5` as the backup. The comparison exposed and fixed a real bug (cut-off answers were being accepted).

## 6. Verification status

Verified by the user: `node --test "test/functions_test/*.test.js"` passes 57; `flutter test` passes; `flutter analyze` shows only 11 info notices that `package:flutter/material.dart` is deprecated (pre-existing).

**Not verified (the chat assistant had no Flutter or Firebase access; you do):**
- The Dart code has never been compiled by the assistant that wrote it (the user's analyze and test runs are the only check). Re-run both and report.
- Firestore rules changes have never been run in the emulator.
- The function has never run against real Firebase or real OpenRouter outside the comparison tool.
- ms and zh template and AI wording has had no native-speaker review.

## 7b. Immediate next tasks (current)

Order agreed with the user: rules first (so a real test does not silently fall back to templates), then the Worker.

1. **Rules deploy:** done 18 Dec (see section 0).
2. **Android build:** done (c2fce43). Start-up crash on the phone fixed in 5e99dd3 (see section 0).
3. **Worker deploy:** done 18 Dec (see section 0). Original steps: free Cloudflare account; in `explanation_worker`: `npm ci`, `npx wrangler login`, `npx wrangler secret put OPENROUTER_API_KEY` (the user types the key at the hidden prompt), `npx wrangler deploy`. Then run the app with `--dart-define=MEEKZ_EXPLANATION_URL=<the printed https address>`.
4. End-to-end test with a **brand-new** screening session; `npx wrangler tail` for `ai_attempt_finished`; Cloudflare dashboard CPU time (free limit 10 ms; if it does not fit, consider Supabase Edge Functions).
5. ~~Remove `cloud_functions`~~: done early in 5e99dd3, because its pin broke start-up.
5a. Bring 5e99dd3 into the feature branches: merge `develop` into `feature/go-no-go-screen`, then `feature/game-wiring`, then `feature/audio-prep`, re-running the tests on each. Do not merge them into `develop` without the user's decision.
5b. Test the **release** APK by installing it and tapping the home-screen icon (not an adb launch): Flutter 3.50 logs that launch intents "not sent by this app" are ignored in release builds.
6. Then wire `lib/game_content/` into the game screen (with audio, after the user approves an audio package). **Before proposing any audio package, check that it works with `android.newDsl=false` and `android.builtInKotlin=false` (the settings in `android/gradle.properties` that AGP 9 needs for the current plugins), and tell the user what was checked.**

## 7. Immediate next task: deploy the function (SUPERSEDED by 7b)

Pending on the user: upgrade the Firebase project to the **Blaze** plan (he will say when done), set a billing budget alert (alerts do not cap spending), and have OpenRouter credits plus a credit limit on the key (done). Then, explaining each step:

1. `npm install -g firebase-tools`, then `firebase login` (check `firebase --version` first; the user may already have done this).
2. `firebase functions:secrets:set OPENROUTER_API_KEY` (the user types the key at a hidden prompt; never ask him to paste it into chat).
3. `firebase deploy --only functions,firestore:rules`; when asked for `OPENROUTER_MODEL`, enter `openai/gpt-6-luna`. First deploy enables several Google APIs and takes several minutes.
4. Test end to end on an Android phone or emulator with a **brand-new screening session** (a session that already has a summary will not call the AI). Check logs with `firebase functions:log` for `generatedBy` and the fallback reason. Confirm the new rule blocks client edits of an AI summary.
5. Update `.env.example` notes if anything changes, and add a short deployment section to `README.md`.

## 8. Major planned work: game content redesign (needs approvals first)

Why: a literature review found game-based screening evidence is early-stage (mostly small, case-control studies; weakest at ages 7 to 8), while the best-supported screening skills are letter-sound knowledge, phonological awareness, rapid naming and number sense; computerised attention tasks cannot diagnose ADHD alone; Malaysia's LINUS programme (teacher-administered, 12 literacy and 12 numeracy constructs) is the local reference. A code audit of `lib/screens/game/game_screen.dart` found:
1. Content is hard-coded in **English**; the session's `language` is ignored; items like rhyme and b/d/p/q do not translate.
2. Prompts are **text only, no audio**, so reading ability is confounded with the skill measured.
3. Only 5 scored items per domain, so accuracy moves in 20-point steps.
4. Only 1 repeated item per domain, so one changed answer sets `randomResponseFlag`, and the classification service then adds points for it twice (2 consistency + 2 random-response).
5. The "attention" items are visual odd-one-out and colour questions, not an attention task.
6. No practice items, no option shuffling, no assets folder, no audio package.

Proposed design (full spec: "Meekz Game Content Specification (Draft v0.1)", a Claude Doc the user can share):
- Session per domain: audio and text instruction, 2 practice items, scored block, rest. Literacy and numeracy: 10 scored items plus 3 repeated items shown at least 4 items later with options reshuffled. Total session at most about 15 minutes. Options shuffled every time.
- Literacy skills: letter-sound (3), first sound or syllable (3), syllable blending (2), word-picture matching (2). ms follows early LINUS constructs; zh uses pinyin initials and finals, first-sound matching and high-frequency Year 1 characters (**which skills target schools teach must be confirmed with a Chinese-language teacher**).
- Numeracy skills: number recognition (2), counting objects to 20 (2), symbolic comparison (2), dot comparison (2), sequence (1), add or subtract within 10 (1); optional Malaysian currency item. Mostly language-light.
- Attention-related task-behaviour: go/no-go, 30 trials (star = tap about 70%, moon or cloud = do not tap about 30%), about 1.5 s per trial, 3 practice trials. Mapping to existing `gameResults` fields: totalQuestions 30; correctAnswers = hits + correct rejections; incorrectAnswers = commissions; missedPrompts = omissions; averageResponseTimeMs = mean time on hits; inactivityCount = 10 s or more with no touch; repeatedErrors = commissions on two consecutive no-go trials; accuracy = balanced accuracy (mean of hit rate and correct-rejection rate); provisional random flag = taps under 200 ms on 20% or more of trials, or taps on 80% or more of no-go trials.
- Timing: response time and the 8 s missed-prompt rule start **after the audio ends**. Question-item random flag: at least 2 of 3 repeated pairs mismatch, or 3 or more answers before audio ends.
- Audio options: (A) recorded adult voice, about 100 clips; (B) pre-generated synthetic voice files, checked for ms and zh (recommended); (C) on-device text-to-speech (fallback only; voice availability varies by phone).
- Engineering steps: content layer with one item bank per language; read language from the session; option shuffling and repeated-pair scheduler; audio playback, instructions and practice flow; go/no-go widget; metric mapping; tests (content integrity, scheduler, metric mapping, go/no-go maths); localise the rest of the UI.

**Update 17 Dec 2026:** the user approved audio option B, the `lib/game_content/` folder, the go/no-go mapping and the revised random-flag rule, and the supervisor (Sir Abdul Wahab) approved the scope change. Built (pure logic, tested, not wired into the screen): item banks (en; ms and zh marked DRAFT, zh literacy skills pending a Chinese-language teacher), option shuffling, repeated-pair scheduler with explicit pair IDs, `provisional_thresholds.dart`, question-item random flag, go/no-go trials/scoring/balanced accuracy. Finding: `saveGameResult` and the classifier both compute accuracy as correct/total, so balanced accuracy cannot reach the classifier without a change in `lib/classification/` (needs explicit instruction). Not started: audio package (ask first), wiring into `game_screen.dart`, practice flow UI, UI localisation.

**Decisions (user, 17 Dec 2026): how go/no-go reaches the classifier.**
- **`lib/classification/` is not changed.** Balanced accuracy stays a computed, stored but **unscored** metric. When the go/no-go screen is wired in, save it as its own field (for example `balancedAccuracy`) next to the existing fields. The `gameResults` create rule checks required fields but has no `hasOnly` list, so an extra field is accepted without a rules change.
- **What the classifier actually scores.** `GameResultService.saveGameResult` and `RiskClassificationService._aggregateDomainMetrics` both recompute `accuracy` as `correctAnswers / totalQuestions`. So the attention-related indicator scores go/no-go on **plain accuracy**: (hits + correct rejections) / 30, not balanced accuracy. A child who taps every picture would get about 70% plain accuracy (balanced: 50%). This is a known limitation for the report.
- **`repeatedErrors` and response time earn no points.** The classifier sums them (`_aggregateDomainMetrics`) but its six point categories are accuracy, consistency, missed prompts, completion, random response and inactivity. `repeatedErrorsHighThreshold` is defined but unused, and `averageResponseTimeMs` is never compared with a threshold. Both are stored for description only.
- The random-response flag is still counted twice (consistency + random response), as noted in section 10.

**Scoring interpretations approved by the user (17 Dec 2026), as implemented in `lib/game_content/`:**
1. `repeatedErrors` counts taps on two no-go trials in a row **among the no-go trials** (stars in between are allowed).
2. Fast taps (under 200 ms) count on **any** scored trial, out of all 30.
3. A reaction time of exactly 200 ms is **not** "under 200 ms"; a share of exactly 20% (fast taps) or 80% (no-go taps) **does** reach the threshold.
4. A skipped question makes its repeated pair **incomplete**, not a mismatch; skips and practice answers never count as "answered before the audio ended".

**Do not implement until the user confirms:** audio approach and permission to add an audio package; permission to add a game content folder; the go/no-go metric mapping and the revised random-flag rule (this touches how results feed `RiskClassificationService`; any change inside `lib/classification/` needs explicit instruction and a matching Chapter 3 update); the supervisor's (Sir Abdul Wahab's) approval of the scope change; ethics and school access for UAT.

## 9. Other pending work (in rough priority order)

1. UI localisation (ms, en, zh), including the required disclaimer (currently English only in the Dart code; the JS templates already have all three).
2. ~~Data deletion path and consent flow~~: done on `feature/app-completion` (client-side, see 0a); rules not yet deployed.
3. ~~Fix `getSummaryForSession`~~ (done on `feature/app-completion`: newest first, sorted in the app, so no composite index is needed). Original note: it takes the first match with no ordering, so after regenerating a summary an older one can show); needs an `orderBy createdAt desc` and a Firestore composite index.
4. Replace `'r'`-stripping in repeated-item IDs (`replaceAll('r','')`) with explicit pair IDs when the game screen is reworked. (Done in `lib/game_content/session_scheduler.dart` via `pairId`; `game_screen.dart` still uses the old trick until it is wired up.)
5. ~~Dart template text still says "counselor"~~ (fixed on `feature/app-completion`; stored role value `school_counselor` unchanged). Still open: and `TemplateExplanationService` is English-only for the disclaimer; fix with the user's permission.
6. UAT support: usability questionnaire (SUS-style), completion rate and time on task, optional test-retest and optional descriptive teacher-agreement check (sample too small for sensitivity or specificity; the report must say so).
7. Report support: Chapter 2 (new literature), Chapter 3 (a new design iteration), Chapter 4 (revised modules and screenshots), Chapter 5 (limitations).

## 10. Known issues and open decisions

- Classification observations (nothing changed; discuss with the user and supervisors): the random-response flag adds points twice and triggers very easily; the "accuracy below 40%" override is redundant because that already scores 3 points; thresholds are provisional and not clinically calibrated.
- 8 moderate npm vulnerabilities remain in deployed dependencies; fixing them needs a major `firebase-admin` upgrade (deferred).
- FlutterFire packages are one generation behind; upgrading is a separate, deliberate task. (The 19 Dec fix stayed inside the existing 3.x/5.x ranges.)
- Two Android apps are registered in Firebase; the extra one is unused.

## 11. Commands the user runs often (Windows cmd, from `meekz_flutter`)

- `node --test "test/functions_test/*.test.js"` (as of 17 Dec: 106 pass, 12 rules tests skipped without an emulator; run `npm ci` inside `functions` first on a fresh clone)
- Rules tests in the emulator (Java 21+): `firebase emulators:exec --only firestore --project demo-meekz "node --test test/functions_test/firestoreRules.test.js"`
- `flutter test` and `flutter analyze`
- `flutter run` (Android phone or emulator)
- Model comparison: set `OPENROUTER_API_KEY` in that window only, then `node functions/tools/compareModels.js openai/gpt-6-luna anthropic/claude-haiku-5.5 --out report.md`

## 12. Your first actions

1. Read `AGENTS.md` fully and this file. Run `git status`, `git log --oneline -10` and `git branch -a`; check whether `develop` exists.
2. Run `npm ci` in `functions`, then the Node tests, `flutter pub get`, `flutter analyze` and `flutter test`. Report the real results, especially anything the chat assistant could not verify.
3. Summarise for the user, in plain language, where things stand and what you will do next.
4. Ask the user (do not assume): whether Blaze is upgraded and the CLI installed; whether the supervisor (Sir Abdul Wahab) has approved the scope change; the audio approach; and permission for the new folder and package in section 8.
5. Proceed with section 7 (deployment) while the section 8 decisions are pending, then start section 8 in small, tested steps, committing to `develop` after each step.
