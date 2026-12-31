<!--
This README describes the package. If you publish this package to pub.dev,
this README's contents appear on the landing page for your package.

For information about how to write a good package README, see the guide for
[writing package pages](https://dart.dev/tools/pub/writing-package-pages).

For general information about developing packages, see the Dart guide for
[creating packages](https://dart.dev/guides/libraries/create-packages)
and the Flutter guide for
[developing packages and plugins](https://flutter.dev/to/develop-packages).
-->

# Trainer Backend

A Flutter package providing a complete client-side SDK to interact with the Trainer app's Supabase backend. It handles authentication, training program management, session logging, and more.

## Features

- **Authentication**: Full auth suite including email/password, Google, and Apple sign-in. Supports OTP verification and password management. Includes optimized token refresh handling for seamless user experience.
- **Program Management**: Full CRUD operations for multi-session training programs.
- **Session & Exercise Management**: Detailed control over session structure, exercise ordering, and parameters.
- **Progressive Overload**: Support for defining and updating template and objective parameters for exercises.
- **Workout Logging**: Comprehensive system for logging completed sessions and exercises.
- **Typed Models**: Strongly-typed data models for all backend entities, ensuring type safety and reducing runtime errors.
- **Environment Configuration**: Easy setup for different environments (e.g., test, production) via a `.env` file.

## Getting Started

### Prerequisites

- A configured Supabase project.
- A Flutter environment.

### Installation

1.  Add `trainer_backend` to your `pubspec.yaml` dependencies.

    **Option A: From pub.dev (if available)**
    ```yaml
    dependencies:
      trainer_backend: ^1.0.0 # Replace with the latest version
    ```

    **Option B: From GitHub**
    This is useful if you want to use the latest development version or if the package is private.

    ```yaml
    dependencies:
      trainer_backend:
        git:
          url: https://github.com/your-username/trainer_backend.git
          # Optionally, specify a branch, tag, or commit hash:
          # ref: main
          # ref: v1.2.3
    ```

2.  Create a `.env` file in the root of your project. This file will store your Supabase credentials.

    ```
    # Test Environment
    TEST_BASE_URL=YOUR_TEST_SUPABASE_URL
    TEST_ANON_KEY=YOUR_TEST_SUPABASE_ANON_KEY

    # Production Environment
    PROD_BASE_URL=YOUR_PROD_SUPABASE_URL
    PROD_ANON_KEY=YOUR_PROD_SUPABASE_ANON_KEY
    ```

    Put nothing else in it: this file is an asset, so every app built with the package ships it, readable by anyone who has the app. Keep secrets such as the database password in `database.env` (gitignored, never bundled). `test/unit/bundled_env_test.dart` checks it.

3.  **Important**: The package needs access to this `.env` file. Ensure you declare it in your `pubspec.yaml` assets. The package loader specifically looks for `packages/trainer_backend/.env`.

    ```yaml
    flutter:
      assets:
        - packages/trainer_backend/.env
    ```

### Initialization

Before using any of the services, you must initialize the backend configuration in your `main.dart` file.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() async {
  // Ensure Flutter is initialized.
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the backend with the desired flavor.
  await TrainerBackendConfiguration.init(
    trainerBackendFlavor: TrainerBackendFlavor.prod, // Or .test
  );

  runApp(const MyApp());
}
```

## Usage

All functionalities are exposed through static methods on service classes.

### Authentication (`AuthService`)

Listen to authentication state changes. The stream emits `AppAuthState` objects (sealed class):

```dart
AuthService.onAuthStateChange.listen((state) {
  if (state is AppAuthenticated) {
    if (!state.isTokenRefresh) {
      // Real sign-in: fetch user data, show welcome screen
    }
    // Token refresh (isTokenRefresh == true): keep current state, no action needed
  } else if (state is AppUnauthenticated) {
    // Signed out or account deleted: redirect to login
  } else if (state is AppAuthPasswordRecovery) {
    // User initiated a password reset
  } else if (state is AppAuthLoading) {
    // Transitioning between states
  }
}, onError: (Object error) {
  // Unexpected error: report it. The stream stays open.
});
```

A token refresh that fails offline emits nothing: the user stays signed in and the refresh is tried again.

Sign up and confirm via OTP:

```dart
try {
  await AuthService.signUp(
    email: 'test@example.com',
    password: 'securepassword123',
    username: 'testuser',
  );

  // Then confirm with the OTP sent by email
  await AuthService.confirmSignUp(email: 'test@example.com', token: '123456');
} on AuthException catch (e) {
  // Handle error
}
```

Other available methods:

| Method | Description |
|---|---|
| `signIn(email, password)` | Email/password sign-in |
| `signInWithGoogle()` | Google OAuth sign-in |
| `signInWithApple()` | Apple OAuth sign-in |
| `signOut()` | Sign out the current user |
| `deleteAccount()` | Permanently delete the user account |
| `resendConfirmationCode(email)` | Resend the OTP confirmation code |
| `sendPasswordResetCode(email)` | Send a password reset OTP |
| `verifyPasswordResetCode(email, token)` | Verify the password reset OTP |
| `updatePassword(newPassword)` | Update the current user's password |
| `getProfileWithInitialData(limit)` | Fetch user profile with initial programs and session logs |
| `currentUser` | Getter for the currently signed-in `User?` |

### Programs (`ProgramsService`)

Full lifecycle management for training programs (CRUD, sessions, favorites).

```dart
// Fetch paginated programs
final List<Program> programs = await ProgramsService.fetchUserPrograms(page: 0, pageSize: 10);

// Fetch every favorite, whole, the most recent program first (no pagination)
final List<Program> favorites = await ProgramsService.fetchFavoritePrograms();

// Fetch one program by its ID
final Program program = await ProgramsService.fetchProgram(programId);

// Create a complete program with sessions and exercises
final Program created = await ProgramsService.createFullProgram(newProgram);

// Update program metadata and session order
final Program updated = await ProgramsService.updateFullProgram(program);

// Add a session to an existing program
final Program withNewSession = await ProgramsService.addSessionToProgram(
  programId: 42,
  session: newSession,
);

// Delete a session (returns the updated program). It also leaves the Objectif
// de la semaine, from the current week on. `today` is the date on the phone;
// the server takes the date in Paris when the two are more than one day apart
final Program afterDelete = await ProgramsService.deleteSession(
  sessionId,
  today: DateTime.now(),
);

// Delete a program entirely (returns the deleted program ID); its sessions
// leave the Objectif de la semaine the same way
final int deletedId = await ProgramsService.deleteProgram(
  programId,
  today: DateTime.now(),
);

// Favorites
final Program faved = await ProgramsService.addProgramToFavorites(programId);
final Program unfaved = await ProgramsService.removeProgramFromFavorites(programId);
```

> **Subscription limits**: `createFullProgram` and `addSessionToProgram` may throw `PostgrestException` with codes like `LIMIT_EXCEEDED:MAX_PROGRAMS:X/Y`, `LIMIT_EXCEEDED:MAX_SESSIONS:X/Y`, `LIMIT_EXCEEDED:MAX_EXERCISES:X/Y`, `SUBSCRIPTION_INACTIVE`, or `SUBSCRIPTION_EXPIRED`.

> **Errors**: `fetchProgram` throws a `TrainerBackendProgramException` with `TrainerBackendProgramErrorCode.programNotFound` for a program that does not exist and for another athlete's program alike.

### Sessions (`SessionsService`)

Update a full session (exercises, parameters, ordering):

```dart
final SessionApiResponse response = await SessionsService.updateFullSession(updatedSession);
final Session authoritativeSession = response.session;
```

> **Subscription limits**: `updateFullSession` may throw `PostgrestException` with codes `LIMIT_EXCEEDED:MAX_EXERCISES:X/Y`, `SUBSCRIPTION_INACTIVE`, or `SUBSCRIPTION_EXPIRED` when adding new exercises.

### History (`HistoryService`)

Log a completed session, retrieve past logs and read a note with its records content:

```dart
// Log a session
final CreateSessionLogResponse response = await HistoryService.createSessionLog(sessionLog);
// response contains the created log, an updated session preview and the
// note's records content (response.records), for the session recap

// Fetch paginated session logs
final List<SessionLog> logs = await HistoryService.fetchUserSessionsLogs(page: 0, pageSize: 10);

// Read one note with its records content, on each opening of its detail
// (no cache): each verdict tells whether a later session has beaten it since
// (« de l'époque »)
final SessionLogWithRecords note = await HistoryService.fetchSessionLogWithRecords(sessionLogId);

// Read the last session and the last record in one call, within the history
// the athlete's offer gives access to; `today` is the date on the phone
final LatestTraining latest = await HistoryService.fetchLatestTraining(today: DateTime.now());
final String? recordText = switch (latest.record) {
  LatestExerciseRecord(:final String exerciseName, :final double value) => '$exerciseName: $value',
  LatestAmrapRecord(:final String sessionName, :final AmrapScoreValue score) => '$sessionName: ${score.rounds} rounds',
  null => null,
};
// latest.isSessionHidden: there is a last session, too old for the offer
```

> **Errors**: `fetchSessionLogWithRecords` throws a `TrainerBackendHistoryException` with `TrainerBackendHistoryErrorCode.sessionLogNotFound` for a note that does not exist and for another athlete's note alike; `setSessionLogMeasures` throws a `TrainerBackendSessionMeasuresException` when it refuses a write.

### Weekly goal (`WeeklyGoalService`)

Save the athlete's Objectif de la semaine (program sessions placed on the weekdays), excuse days with Jokers, and read the current week, the last four finished ones, the older ones by pages, the Semaines de suite and the Prochaine séance, judged by the server:

```dart
// `today` is the date on the phone; `firstWeekday` its first day of the week,
// from DateTime.monday (1) to DateTime.sunday (7)
final TrainingWeekOverview overview = await WeeklyGoalService.fetchTrainingWeek(
  today: DateTime.now(),
  firstWeekday: DateTime.monday,
);
// overview.goal: null without a goal; the week then holds the sessions done
// overview.currentWeek: seven days with their sessions, the count (doneCount of
// targetCount), the extra sessions (extraCount), the verdict
// overview.pastWeeks: the last finished weeks, the most recent first; four at
// most, none before the week of the first goal
// overview.streak: the Semaines de suite; null without a goal
// overview.nextSessions: the Prochaine séance; those of today still to do,
// otherwise a single one on a later day; empty without a goal

// Read the older weeks, ten per page, from the one before overview.pastWeeks
// down to that of the first goal; streakLength is that of the whole run, even
// over two pages
final PastTrainingWeeks older = await WeeklyGoalService.fetchPastWeeks(
  page: 0,
  today: DateTime.now(),
  firstWeekday: DateTime.monday,
);
// older.weeks: the most recent first; older.isLastPage: no older week follows

// Save the whole goal, all or nothing: up to ten sessions per weekday, those
// of one weekday in the order they were placed. Returns the week up to date
final TrainingWeekOverview updated = await WeeklyGoalService.setWeeklyGoal(
  sessions: const <WeeklyGoalPlacement>[
    WeeklyGoalPlacement(weekday: DateTime.monday, sessionId: 12),
    WeeklyGoalPlacement(weekday: DateTime.thursday, sessionId: 13),
  ],
  today: DateTime.now(),
  firstWeekday: DateTime.monday,
);

// Put a Joker on one or several days, all or nothing; another reason replaces
// that of a day that has one. Returns the week up to date
final TrainingWeekOverview excused = await WeeklyGoalService.setJokers(
  days: <DateTime>[DateTime(2026, 12, 31), DateTime(2027, 1, 1)],
  reason: JokerReason.vacation, // null removes the Jokers of these days
  today: DateTime.now(),
  firstWeekday: DateTime.monday,
);
```

> **Errors**: `setWeeklyGoal` throws a `TrainerBackendWeeklyGoalException` with `TrainerBackendWeeklyGoalErrorCode.sessionNotFound` when some sessions do not exist or belong to another athlete; its `sessionIds` tells which. An empty goal and more than ten sessions on a weekday are `TrainerBackendRpcException`s. `setJokers` throws a `TrainerBackendJokerException` with `TrainerBackendJokerErrorCode.dayNotAllowed` when some days are neither in the current week nor in the last four finished ones; its `days` tells which, and nothing changes. An empty list of days is a `TrainerBackendRpcException`.

### Subscriptions (`SubscriptionsService`)

Complete subscription management combining **Supabase** (limits, entitlements, usage) and **RevenueCat** (purchases, offerings, customer info).

#### Setup

RevenueCat must be configured once after user authentication:

```dart
await SubscriptionsService.configureRevenueCat(
  apiKey: 'your_revenuecat_api_key', // test_, appl_, or goog_ prefix
  userId: AuthService.currentUser!.id,
);
```

#### Subscription info (Supabase)

```dart
// Get the active subscription summary (falls back to Free if none)
final SubscriptionSummary summary = await SubscriptionsService.getUserSubscriptionSummary();

// Check if the user can access a specific feature
final FeatureAccess access = await SubscriptionsService.checkFeatureAccess(featureKey: 'premium_feature');
if (access.hasAccess) {
  // Grant access
}

// Get limits with current usage counts (programs, exercises, sessions)
final SubscriptionLimitsWithUsage usage = await SubscriptionsService.getUserLimitsWithUsage();
```

#### Purchases (RevenueCat)

```dart
// Fetch available offerings and packages
final Offerings? offerings = await SubscriptionsService.getOfferings();

// Purchase a package (returns a SubscriptionSummary for immediate UI update)
final SubscriptionSummary result = await SubscriptionsService.purchasePackage(package: selectedPackage);

// Restore previous purchases
final CustomerInfo restored = await SubscriptionsService.restorePurchases();

// Get current customer info
final CustomerInfo info = await SubscriptionsService.getCustomerInfo();

// Get the platform subscription management URL (App Store / Play Store)
final String? managementUrl = await SubscriptionsService.getManagementURL();
```

## Data Models

The package includes a comprehensive set of data models to represent all backend entities:
- **`Program`**: A collection of `Session` objects.
- **`Session`**: A single workout day, composed of `Exercise` objects. Exists as a sealed class (`ClassicSession`, `AmrapSession`, etc.).
- **`Exercise`**: A specific exercise within a session, with `templateParameters` and optional `objectiveParameters` for progression.
- **`SessionLog`**: A record of a completed workout, containing `RoundLog` and `ExerciseLog` data. Its `localDay` is the date on the phone when the session really started, pauses included: the app sends it, the server keeps it as sent, and refuses a session without one.
- **`CreateSessionLogResponse`**: The recorded `sessionLog`, the updated session preview and its `records` (a `SessionLogRecords`).
- **`SessionLogRecords`**: The records content of a note, computed by the backend at the date of its session: per exercise (`ExerciseRecords`) its records, its progress since the last time, its Histogramme des charges and whether it has a sheet; the AMRAP score for an AMRAP note. Each verdict carries `beatenSince` once a later session has beaten it (« de l'époque »). Each session it dates, a bar of the histogram or a `beatenSince`, has its `localDay` next to its `startedAt`: the day kept with that session.
- **`SessionLogWithRecords`**: A note (`sessionLog`) with its `records`, as `fetchSessionLogWithRecords` returns it.
- **`TrainingWeekOverview`**: The Objectif de la semaine (`goal`, a `WeeklyGoal`), the current week and the last four finished ones (`TrainingWeek`s), the Semaines de suite (`streak`), the Prochaine séance (`nextSessions`) and whether the athlete has a program. Each `NextSession` has its day, its session and its program; it is never one missed, already done or excused, and comes from the next week once nothing is left in this one. When its day is later than `today`, the day of today in `currentWeek` tells a rest day (`isRestDay`) from a day whose sessions are done. A week is `inProgress`, `met`, `missed`, `excused` or `noGoal`; its `streakLength` is the length of the run of weeks it belongs to, 0 when it is missed. Each `TrainingWeekDay` holds its Joker (`joker`, a `JokerReason`) and its sessions with their state, the day they are placed on, the day they were done and their note. A placed session done early or caught up is on both days: `done` on the day it was done, `doneAnotherDay` on its planned one. One placed on a day already passed is `startsNextWeek`, unless it was already done at the moment it was placed: done later, even the same day, it is an extra session or ticks another place. `TrainingWeek.startsNextWeek` tells when the whole goal is so. Not done, a placed session is `excused` on a day with a Joker, otherwise `toCatchUp` until the week ends, then `notDone`. A session done beyond the `history_days` of the offer keeps its state and its days, without its name nor its note (`isHidden`). Both are said by the server: the app deduces neither from the rest.
- **`PastTrainingWeeks`**: A page of the finished weeks older than those of the overview (`weeks`, `TrainingWeek`s in the same format, the most recent first, ten at most), and whether it is the last one (`isLastPage`).
- **`SubscriptionSummary`**: Active subscription with entitlement, product info, and limits.
- **`FeatureAccess`**: Result of a feature access check (`hasAccess`, `featureKey`, `limits`).
- **`SubscriptionLimitsWithUsage`**: Subscription limits combined with current usage counts.
- **`CustomerInfo`**: RevenueCat customer data (entitlements, active subscriptions).
- **`Offerings`** / **`Package`**: RevenueCat offerings and purchasable packages.

All models are strongly-typed and include `fromJson`/`toJson` methods for easy serialization.

## Adding a New Subscription Product

When a new subscription product is added in the App Store Connect, Google Play Console, or RevenueCat dashboard, the following file **must** be updated in this package:

### `lib/constants/subscription.constants.dart`

This file contains `SubscriptionConstants.productToEntitlement`, a static map that associates each **RevenueCat product identifier** to its **entitlement key** (`Premium`, `Basic`, etc.).

```dart
static const Map<String, String> productToEntitlement = <String, String>{
  // App Store fr.trainer.app
  'fr.trainer.app.premium_monthly': 'Premium',
  'fr.trainer.app.premium_annual': 'Premium',
  'fr.trainer.app.basic_monthly': 'Basic',
  'fr.trainer.app.basic_annual': 'Basic',

  // Test Store and App Store fr.trainer.test
  'premium_monthly_subscription': 'Premium',
  'premium_annual_subscription': 'Premium',
  'basic_monthly_subscription': 'Basic',
  'basic_annual_subscription': 'Basic',

  // Play Store (Android)
  'premium_monthly:pm': 'Premium',
  'premium_annual:pa': 'Premium',
  'basic_monthly:bm': 'Basic',
  'basic_annual:ba': 'Basic',
};
```

### Step-by-step process

1. **Create the product** in the relevant store console (App Store Connect and/or Google Play Console).
2. **Create or attach the product** in the RevenueCat dashboard, linking it to the appropriate entitlement (`Premium`, `Basic`, etc.).
3. **Add a new entry** in `productToEntitlement` using the exact product identifier from RevenueCat as the key and the entitlement lookup key as the value.
4. **Note on identifiers**:
   - The published App Store app uses `fr.trainer.app.premium_monthly`. The Test Store and `fr.trainer.test` keep `premium_monthly_subscription`.
   - Android (Play Store) products use the `product:basePlan` format (e.g., `premium_monthly:pm`).
5. **Publish** a new version of the package so the consuming app picks up the mapping.

> **Why is this needed?** RevenueCat's `getOfferings()` returns packages without entitlement information. This local mapping is used by the SDK to enrich each package with its `entitlementIdentifier`, which is required before calling `purchasePackage()`.

## Additional Information

To report a bug or request a feature, please file an issue on the project's repository. We appreciate your contributions!
