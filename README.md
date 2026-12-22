# Meekz

**A gamified mobile screening prototype that gives adults preliminary learning-related risk indicators for Malaysian children aged 6 to 8.**

Meekz is a Final Year Project (Bachelor of Computer Science (Hons), University of Technology Sarawak). A parent, teacher or school counsellor runs short tap-based activities with a child on an Android phone. The app records how the child responds, a fixed rule-based module turns those responses into indicators, and an AI service explains the result in plain language.

> **Meekz is not a diagnostic tool.** It does not diagnose dyslexia, dyscalculia, ADHD or any learning disability. Its outputs are preliminary screening indicators only and must not replace professional assessment by qualified medical, psychological or educational professionals.

---

## Project status

FYP2 is in progress (December 2026 to January 2027).

| Branch | What it holds |
|---|---|
| `main` | Last stable baseline. Updated at the final merge. |
| `develop` | Main working line: Cloudflare Worker for AI explanations, deployment fixes, handoff notes. |
| `feature/app-completion` | **Latest complete app**: tap-target games plus history, consent, deletion and account features. Being phone-tested before it is merged into `develop`. |
| `feature/localisation` | Malay, English and Mandarin interface text (in progress). |
| Older `feature/*` branches | Earlier steps of the game redesign, already included in `feature/app-completion`. |

To see the newest code, switch to the `feature/app-completion` branch.

## What the app does

**Screening activities (three domains)**
- **Literacy-related:** tap the letter or picture that matches a spoken sound.
- **Numeracy-related:** tap the bigger group of dots or the bigger number, count objects, find a spoken number.
- **Attention-related task behaviour:** a go/no-go game: tap the star, hold back on the moon or cloud.

Each domain has practice items, shuffled tile positions and repeated items to check consistency. Response times are measured from the end of the spoken prompt.

![Structure of a screening session](docs/images/screening-session.png)

**Results**
- A rule-based module gives each domain an indicator of **low, moderate, high or inconclusive**, plus a reliability label (Reliable, Review needed, Incomplete). The scoring rules are fixed and documented, so the same responses always give the same result.
- An AI service writes a short plain-language explanation of the result. It never decides or changes an indicator.
- Every report shows referral guidance prompts and the non-diagnostic disclaimer.

**For the adult**
- Email and password accounts with consent before use and before each screening.
- Child profiles (ages 6 to 8) with a preferred language, screening history, past reports and comparison of two screenings.
- Resume or discard unfinished screenings.
- Recycle Bin (30 days), permanent deletion of a child's data, account deletion and consent withdrawal.

<p align="center"><img src="docs/images/report-screen.jpg" width="300" alt="Screening report on a phone"></p>

## Architecture

![System architecture](docs/images/architecture.png)

| Layer | Technology |
|---|---|
| Mobile app | Flutter (Dart), Riverpod, go_router; Android |
| Sign-in | Firebase Authentication (email and password) |
| Database | Cloud Firestore with owner-only security rules |
| AI explanation service | Cloudflare Worker (free plan) |
| AI provider | OpenRouter |
| Testing | Flutter test, Node.js test runner, Firebase emulator |

### How the AI explanation is kept safe

![AI explanation flow](docs/images/ai-explanation-flow.png)

- **The rules decide, the AI explains.** The model receives the indicators as input and cannot change them.
- **No personal data is sent.** The model receives only anonymised indicator levels and task measures: no names, ages or identifiers. Requests are sent with data collection denied.
- **The key never leaves the server.** The AI provider key exists only as a Cloudflare Worker secret, never in the app or this repository.
- **The Worker checks who is asking.** It verifies the user's Firebase ID token and reads data with that user's own token, so the Firestore rules decide what can be read.
- **Every answer is validated.** Language, length, completeness and a safety filter that blocks diagnostic wording are all checked before anything is shown.

## Repository structure

```
meekz_flutter/
├── lib/                  Flutter app (screens, services, models, widgets)
│   └── classification/   Rule-based risk classification (fixed scoring rules)
├── explanation_worker/   Cloudflare Worker for the AI explanation (on develop and later)
├── functions/            Safety filter and templates (reference copy, not deployed)
├── test/                 Dart and Node.js tests
├── firestore.rules       Database security rules
└── AGENTS.md             Rules for AI coding assistants working on this repo
docs/images/              Diagrams and screenshots used in this README
```

## Running the app locally

You need Flutter, an Android device or emulator, and access to a Firebase project.

```bash
cd meekz_flutter
flutter pub get
flutter test
flutter run --dart-define=MEEKZ_EXPLANATION_URL=<your-worker-address>
```

Without `MEEKZ_EXPLANATION_URL`, the app runs but cannot request AI explanations. The Worker's own setup and deployment steps are in `meekz_flutter/README.md` on the `develop` branch.

## Testing

Latest results on `feature/app-completion` (21 December 2026):

| Check | Result |
|---|---|
| Flutter tests | 475 passed, 0 failed |
| Node.js tests | 106 passed, 0 failed |
| Firestore rules tests (emulator) | 30 of 30 passed |

Key checks were also broken on purpose to confirm the tests catch real faults.

## Known limitations

- Scoring thresholds are provisional and have not been validated with Malaysian children or reviewed by clinical experts.
- Malay and Mandarin content is draft until reviewed by native speakers.
- Audio prompts are not yet included; an adult reads the prompts aloud.
- Android only.

## Project information

- **Author:** Gideon Azriel anak Gandy
- **Programme:** Bachelor of Computer Science (Hons), School of Computing and Creative Media, University of Technology Sarawak
- **Supervisor:** Sir Abdul Wahab
- **Examiner:** Dr Siew Ping Yiiong
