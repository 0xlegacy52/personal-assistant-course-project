## Implementation Overview

The Android application uses Flutter Material components, local SQLite, and the Android notification service. Account creation and access, profile changes, all six record lists, both filtered summaries and budget alerts are available from five destinations. A fresh installation has no sample account. Reviewers can create one with fictional data.

| Destination | Implemented behavior |
| :---------------- | :--------------------------------------------------------------- |
| Overview | Seven-day schedule, pending tasks, active goals, current budgets, alert history and quick actions. |
| Planner | Appointment, task and event lists, editors, deletions, conflict confirmation and reminder retry. |
| Goals | Goal editor, progress and status, history filtered by dates and saved status. |
| Money | Budgets, expenses, balances, per-budget threshold and financial summary. |
| Account | Display name, email identifier, password change and sign-out. |

## Architecture and SOLID

| Layer | Components and responsibility |
| :--------------------- | :--------------------------------------------------------- |
| View | Home, AuthView, RecordEditor, AccountEditor and SummaryView render state, gather input and display validation, save results and warnings. |
| Controller | WorkspaceController owns the active session, validates input, coordinates conflict confirmation, applies writes and refreshes the owner's snapshot. |
| Model | Account and immutable Record subtypes represent domain values. Commitment shares interval behavior. Workspace calculates filtered views and budget totals. |
| Storage | SqlStore and OwnerWrite coordinate SQLite queries, row ownership and transaction boundaries. |
| Platform adapters | Pbkdf2Hasher derives credentials, using a native Android worker in the app. AndroidReminders talks to the Android service and returns a scheduling outcome. |

- **Single responsibility:** rendering, validation/coordination, storage and OS operations have their own boundaries.
- **Open/closed:** new implementations of PasswordHasher or ReminderGateway can replace existing adapters. The closed Record set keeps serialization exhaustive, so a new domain subtype intentionally updates decoding.
- **Liskov substitution:** Appointment and Event share Commitment's interval behavior. Record snapshots and writes accept either through the same contract.
- **Interface segregation:** password hashing and reminder scheduling use separate small interfaces.
- **Dependency inversion:** the controller receives its password and reminder adapters through interfaces. SQLite remains a concrete owner-scoped store, suitable for the prototype and replaceable in tests through a SQLite factory.

Encapsulation is demonstrated by private controller fields and typed, immutable record values. The Record contract is abstract, the Commitment subclasses illustrate inheritance, and serialization uses polymorphic toMap methods.

## Data and Event Flows

Accounts have a normalized, unique email and a salted, versioned password credential. PBKDF2-HMAC-SHA-256 uses 600,000 iterations and a per-account 16-byte salt. The application uses its Android storage sandbox and disables Android backup. Password protection does not encrypt users' business records.

SQLite uses separate accounts, records, progress, alerts and reminder work tables. Business fields are serialized in a versioned SQLite schema as typed JSON payloads. All business queries and writes use owner keys. A transaction holds goal/history updates and expense/alert updates together. Positive monetary values are integers in piastres. Date-only values use YYYY-MM-DD and timed values are persisted as UTC instants.

An event save commits the record and its pending reminder work before the controller calls Android. The job has the same stable ID as the event. Replacing a reminder removes the old schedule first. Permission denial reports the state after save and offers retry. An interrupted request can be resumed at sign-in. A generic private notification avoids exposing event details in notification text. Actual delivery depends on Android settings; schedules are inexact.

## Running the Prototype

Use Flutter 3.50.1 and Dart 3.14 with Android SDK 36 and JDK 21. Android 8 (API 26) is the minimum. The installed app works offline. From the app directory run `flutter pub get`, `flutter analyze` and `flutter test`. With an Android device or emulator connected, run `flutter run`. The evaluation APK uses development signing and can be installed with `adb install -r`. Use a fictional email and a password of at least ten characters.
