# PAPA — Educational Platform for Logical & Algorithmic Reasoning

PAPA is a Flutter mobile and desktop/web educational application designed to help students build step-by-step logical and algorithmic thinking through progressive challenges and interactive exercises.

## Features

- **Onboarding & Authentication**: Interactive mascot onboarding, sign-up, login, and password recovery powered by Supabase Auth.
- **Learning Trails & Problem Catalog**: Categorized challenges by difficulty and algorithmic topic (`simulation`, `sorting`, `complete_search`, `two_pointers`, `prefix_sum`, `ad_hoc`, `greedy`, `recursion`).
- **Interactive Quiz Flow**: Step-by-step reasoning quizzes with hints, life-based gamification, retry mechanics, and animated mascot feedback.
- **Logic Lab ("Oficina")**: Visual step ordering and block-based algorithm builder with step-by-step execution trace and Big-O complexity chart comparison.
- **Progress & Profile Analytics**: Completion tracking, accuracy metrics, skill radar, study calendar, daily study goal slider, and native Android study reminders / haptic feedback.

## Project Structure

```text
papa/
├── android/                  # Native Android host & reminder/haptic integration (br.uesb.papa)
├── ios/                      # Native iOS host configuration (br.uesb.papa)
├── linux/                    # Native Linux host configuration (br.uesb.papa)
├── macos/                    # Native macOS host configuration (br.uesb.papa)
├── windows/                  # Native Windows host configuration
├── web/                      # Web PWA manifest and entry point
├── lib/
│   ├── components/           # Reusable UI widgets, charts, and visual tokens
│   ├── controllers/          # State controllers (ProgressController, LabProgramController, etc.)
│   ├── mocks/                # Deterministic mock services and sample data for tests
│   ├── models/               # Domain models and lab challenge engines
│   ├── screens/              # Application screens
│   ├── services/             # Supabase, authentication, quiz, progress, and device services
│   └── main.dart             # Application entry point
└── test/                     # Unit and widget test suite
```

## Tech Stack

- **Frontend**: Flutter (Dart SDK `^3.13.4`)
- **Backend & Auth**: Supabase (`supabase_flutter`)
- **Local Persistence**: `shared_preferences`
- **Configuration**: `flutter_dotenv` + compile-time `--dart-define`

## Environment & Configuration

| Variable | Source | Bundled in Release | Purpose |
|---|---|---|---|
| `SUPABASE_URL` | `papa/.env` | Yes (asset) | Public Supabase project URL |
| `SUPABASE_ANON_KEY` | `papa/.env` | Yes (asset) | Public Supabase anonymous key (enforced by Row Level Security) |
| `TEST_EMAIL` | `--dart-define` / `dev.json` | **No** (debug only) | Optional QA test account email for quick login during local development |
| `TEST_PASSWORD` | `--dart-define` / `dev.json` | **No** (debug only) | Optional QA test account password for quick login during local development |

1. Copy `.env.example` to `.env` inside `papa/` and configure `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Never commit `.env` or place `TEST_EMAIL` / `TEST_PASSWORD` inside `.env`.
2. *(Optional, debug only)* Create `papa/dev.json` (git-ignored) with `TEST_EMAIL` and `TEST_PASSWORD`, or pass them directly with `--dart-define`.

## Getting Started

1. Install dependencies:
   ```powershell
   cd papa
   flutter pub get
   ```
2. Run static analysis and tests:
   ```powershell
   flutter analyze
   flutter test
   ```
3. Run in debug mode (with optional test-account shortcut):
   ```powershell
   flutter run --dart-define=TEST_EMAIL=student@example.com --dart-define=TEST_PASSWORD=your-test-password
   ```
   On Android devices where Impeller is disabled:
   ```powershell
   flutter run --no-enable-impeller --android-skip-build-dependency-validation
   ```

## Internal Development & Testing Tools

The codebase includes internal helpers intended solely for automated testing and local developer verification:

- [`lib/components/dev_login_button.dart`](lib/components/dev_login_button.dart): Renders a secondary `"Entrar com conta de teste"` button on the login screen only when `kDebugMode` is `true` and both `TEST_EMAIL` and `TEST_PASSWORD` are supplied via `--dart-define`. Tree-shaken from release builds.
- [`lib/components/lab_dev_presets.dart`](lib/components/lab_dev_presets.dart): Provides `LabDevTools` and intentionally suboptimal presets (`labSlowPresets`) to validate Big-O detection and complexity charts inside Logic Lab. Guarded by `if (kDebugMode)` so it is excluded from release builds.
- [`lib/mocks/`](lib/mocks/): Contains `progress_mock.dart` (`ProgressMock`) and `progress_service_mock.dart` (`ProgressServiceMock`) with deterministic synthetic datasets used exclusively by unit/widget tests and offline UI development.

## Authors

Amanda, Ângela, Breno Couto, Iury Ramos, Luan Alves Lélis Costa, Lucas Chaves — Universidade Estadual do Sudoeste da Bahia (UESB).

## License

This project is licensed under the MIT License — see [LICENSE](../LICENSE) for details.
