# PAPA — Educational Platform for Logical & Algorithmic Reasoning

PAPA is a Flutter mobile and web educational application designed to help students build step-by-step logical and algorithmic thinking through interactive challenges inspired by the **USACO Bronze** track.

## Features

- **Onboarding & Authentication**: Interactive mascot onboarding, sign-up, login, and password recovery powered by Supabase Auth.
- **Learning Trails & Problem Catalog**: Categorized challenges by difficulty and algorithmic topic (`simulation`, `sorting`, `complete_search`, `two_pointers`, `prefix_sum`, `ad_hoc`, `greedy`, `recursion`).
- **Interactive Quiz Flow**: Step-by-step reasoning quizzes with hints, life-based gamification, retry mechanics, and animated mascot feedback.
- **Logic Lab ("Oficina")**: Visual step ordering and block-based algorithm builder with execution trace and complexity chart comparison.
- **Progress & Profile Analytics**: Completion tracking, accuracy metrics, skill radar, study calendar, daily study goal slider, and native Android study reminders / haptic feedback.

## Project Structure

```text
papa/
├── android/                  # Native Android host & reminder/haptic integration (br.uesb.papa)
├── ios/                      # Native iOS host configuration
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
- **Configuration**: `flutter_dotenv`

## Getting Started

1. Copy `.env.example` to `.env` inside `papa/` and configure `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
2. Install dependencies:
   ```powershell
   cd papa
   flutter pub get
   ```
3. Run static analysis and tests:
   ```powershell
   flutter analyze
   flutter test
   ```
4. Run on Android device:
   ```powershell
   flutter run --no-enable-impeller --android-skip-build-dependency-validation
   ```

## Authors

Amanda, Ângela, Breno Couto, Iury Ramos, Luan Alves Lélis Costa, Lucas Chaves — Universidade Estadual do Sudoeste da Bahia (UESB).
