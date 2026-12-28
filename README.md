# Repsi Run

A personal running app for Android: it tracks runs like Strava and coaches you like Runna. It is built with Flutter, with Supabase as a free backup.

- **Download:** get the APK from the [latest release](https://github.com/repsi-technologies/repsi-run/releases/latest)
- **Your training plan, with example weeks:** [docs/TRAINING_PLAN.md](docs/TRAINING_PLAN.md)
- **Status:** builds, and is tested on small Android emulators after every change. It has not been on a real run yet. A few percent of starts fail on the Android 10 emulator, and a blank Flutter app does the same there, so try it on a real Android 10 phone before relying on it.

## Features

| Area | What you get |
|---|---|
| Live run | Distance, time, pace now, average pace and a route map. Pauses by itself when you stop. Keeps tracking with the screen off |
| Voice coach | Announces each kilometre, each workout step and its target pace, and tells you when you are too fast or too slow |
| Training plans | 5K, 10K, half, full marathon, ultra (50, 80 or 100 km) or any distance from 3 to 160 km. Built around your experience, weight, height, 5K time, goal time, race date and 3 to 6 days a week. There is a run and walk plan if you cannot run 5 km yet |
| Calendar | The plan as a month. Tap a day to see its workout. Today also shows tomorrow's |
| Workouts | Easy, long, tempo, intervals, race day, leg, core and mobility routines with a rest timer, warm-up drills before fast runs and stretches after every run |
| After a run | Map, splits, climb, calories, effort, notes, and your fastest 1 km, 5K, 10K, half and marathon |
| Progress | 12-week chart, weekly streak, personal bests, race predictions, training paces and shoe distance |
| Safety net | The run is saved on the phone every 10 seconds. If the app closes, the run is waiting in Activity next time |
| Strava | Upload new runs by themselves (needs a one-time setup, see below), or share any run as a GPX file |
| Backup | Runs, plan and settings are copied to your own Supabase project when you sign in |

Left out on purpose: followers, likes, segments and clubs. They only make sense with other people.

### What I would add next, in this order

1. Adding a run by hand, for treadmill runs (distance comes from GPS, so indoor runs are not tracked)
2. GPX import, to bring in old Strava runs
3. Heart rate from a watch or strap, through Android's Health Connect
4. A plan that adjusts itself after missed weeks or faster runs
5. Sharing your live location with family
6. A Wear OS watch app

## Build it and put it on your phone

You do this once. It uses free tools only.

**1. Install Flutter.** Follow [Install with VS Code](https://docs.flutter.dev/install).

**2. Install Android Studio.** In its SDK Manager, tick:

- SDK Platforms: API level **36** and **37**
- SDK Tools: Build-Tools, Command-line Tools, Platform-Tools, CMake and NDK

Flutter's [Android setup page](https://docs.flutter.dev/platform-integration/android/setup) shows where these are.

**3. Accept the Android licences, then check the setup.**

```powershell
flutter doctor --android-licenses
```

```powershell
flutter doctor
```

**4. Open a terminal in this folder and add the missing Android files.** This only adds files. It does not replace the ones already here.

```powershell
flutter create --platforms=android --org com.repsi --project-name repsi_run .
```

**5. Get the packages, then check the code.**

```powershell
flutter pub get
```

```powershell
flutter analyze
```

```powershell
flutter test
```

**6. Install it on your phone.** Turn on Developer options and USB debugging on the phone, plug it in, then run:

```powershell
flutter run --release
```

If a build error mentions the folder path, move the project to a folder without a space in its name, such as `E:\repsi_run`.

### Without installing anything

GitHub builds and tests the app after every push, using [.github/workflows/android.yml](.github/workflows/android.yml). Sign in to GitHub, open the Actions tab, pick the latest run and download `repsi-run-apk`.

Every one of these builds is signed with a new temporary key, so you must uninstall the old version before installing a new one. Sign in to the backup first, or you lose your runs.

## First start on the phone

1. Allow location and notifications when asked.
2. In Settings, tap **Keep tracking with the screen off** and allow it.
3. In Settings, create an account with **the same email as your Supabase account**. Supabase's free email service only sends to that address. Tap the link in the email. The page it opens may not load, but your account is confirmed. Go back to the app and sign in.
4. Open the Plan tab and create your plan.
5. Take a 10-minute walk with it before you trust it with a long run.

Do not swipe the app away from the recent apps list during a run. That stops the tracking.

## How it is organised

| Module | Folder | Job |
|---|---|---|
| Tracking | [lib/tracking](lib/tracking) | GPS, distance, pace, splits, auto-pause, workout steps, voice |
| Training | [lib/training](lib/training) | Fitness model, plan builder, strength routines, records and totals |
| Strava | [lib/strava](lib/strava) | GPX files, connecting and uploading |
| Data | [lib/data](lib/data) | Files on the phone, Supabase backup, and the state the screens read |
| Models | [lib/models](lib/models) | Run, plan and settings |
| Screens | [lib/screens](lib/screens) | Today, Plan, Activity, Progress, live run, setup and settings |
| Widgets | [lib/widgets](lib/widgets) | Map, chart, splits table and other shared pieces |
| Core | [lib/core](lib/core) | Formatting, distance maths, ids and colours |
| Database | [supabase/migrations](supabase/migrations) | Tables and the rules that keep your data private |
| Android | [android](android) | Permissions and build settings |
| Tests | [test](test) and [tool](tool) | Checks for the code, and a test that uses the app on an emulator |

### What happens when you use it

1. **Plan.** `plan_setup_screen.dart` collects your answers and `plan_generator.dart` turns them into weeks of workouts.
2. **Start.** Today shows the session. Starting it opens `run_screen.dart`, and `run_controller.dart` switches on the GPS.
3. **Run.** Each GPS position goes to `run_tracker.dart`, which ignores bad ones and updates distance, pace and splits. Once a second `workout_engine.dart` checks which step you are on and what the voice should say.
4. **Finish.** You review the run and save it. It is stored on the phone first, and the workout is ticked off.
5. **Back up.** `sync_service.dart` copies it to Supabase. With no signal, it catches up later.

### Where to change things

| To change | Edit |
|---|---|
| Weekly distance, long runs, sessions | `_profiles` in [plan_generator.dart](lib/training/plan_generator.dart) |
| Strength exercises | [strength_library.dart](lib/training/strength_library.dart) |
| Auto-pause and GPS limits | [run_tracker.dart](lib/tracking/run_tracker.dart) |
| Colours and number style | [theme.dart](lib/core/theme.dart) |
| Supabase project | [config.dart](lib/config.dart) |

## Supabase

The project is called **repsi-run**. The tables are already created:

| Table | Holds |
|---|---|
| `runs` | One row per run |
| `run_tracks` | The GPS points of each run |
| `plans` | Your current plan |
| `profiles` | Your settings |

Row level security is on, so a signed-in user can only read and change their own rows. The key in `config.dart` is the publishable one, which is meant to be inside apps. Never put a secret key there.

## Strava

**Free, works now:** open a run, tap **Share GPX file**, and add the file at [strava.com/upload](https://www.strava.com/upload).

**Automatic upload** needs a Strava API application, and [Strava requires a paid subscription](https://developers.strava.com/docs/getting-started/) to create one. To switch it on:

1. Create the application at [strava.com/settings/api](https://www.strava.com/settings/api). Set **Authorization Callback Domain** to `tliyrnacuirqhaztygms.supabase.co`.
2. In the Supabase dashboard of repsi-run, open Edge Functions, then Secrets, and add `STRAVA_CLIENT_ID` and `STRAVA_CLIENT_SECRET`. Never put the secret in this repository.
3. In the app, open Settings and tap **Connect with Strava**. No new version of the app is needed.

A new Strava application only [works for your own account](https://developers.strava.com/docs/rate-limits/) until you raise the limit in Strava's settings. Pauses are left out of the uploaded times, so Strava shows moving time only.

The secret is used only by the function in [supabase/functions/strava](supabase/functions/strava/index.ts), which stores nothing. Your Strava sign-in stays on the phone.

## What it costs

Nothing. Flutter, Android Studio, the Supabase free plan and OpenStreetMap are free, and GPS and voice run on the phone. You install the app directly, so there is no Play Store fee.

Two limits to know about:

- Supabase [pauses free projects](https://supabase.com/docs/guides/platform/free-project-pausing) after about a week with little use, and emails you first. The app keeps working and your runs stay on the phone. Restore the project from the Supabase dashboard and the backup carries on.
- OpenStreetMap's free map images are for light, personal use. If you ever publish the app, switch to a paid map provider.

## Look and pictures

The app uses Repsi's logo, its teal, white and orange, and its Gabarito and Figtree fonts (`lib/core/theme.dart`).
The exercise GIFs and the Android 7 icon are drawn by `tool/art/exercises.html`. To change one, edit
its pose there and run `python tool/art/build.py <path to Edge or Chrome>`.
Fonts are under the SIL Open Font License (`assets/fonts/OFL.txt`), photo sources are in
`assets/photos/README.md`.
