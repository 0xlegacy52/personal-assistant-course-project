## Verification Procedure

The automated suite uses a real SQLite database for owner isolation and persistence. Notification unit tests substitute a deterministic fake, so those tests establish scheduling requests and status reporting. The actual Android delivery path is exercised separately when an emulator is available.

| Manual case | Actions and expected observation |
| :--------------- | :---------------------------------------------------------- |
| M-01 / AT-01–03 | Register Alex and Casey. Verify successful sign-in, invalid credentials, profile update and isolation. |
| M-02 / AT-04–07 | Add an appointment and a colliding event, return to edit then confirm. Add a pending task and complete it. Edit a goal to 100%. |
| M-03 / AT-08 | Deny permission on an upcoming reminder. Verify the event survives. Enable permissions, retry and leave the app in the background. Check the Android notification. |
| M-04 / AT-09–13 | Create an EGP 100 Food budget at 80%, enter EGP 80 and exceed EGP 100. Verify both alerts, signed balance and category-filtered total. |
| M-05 / AT-15 | Relaunch after closing the process. Confirm sign-in is required and saved records are restored. |
| M-06 / NFR-05 | Load 100 synthetic records and measure 10 dashboard opens and 10 simple record saves on a noted Android device. Record observations against the two-second target. |

## Verification Results

| Check | Result and scope |
| :----------------- | :---------------------------------------------------- |
| Flutter static analysis | Passed. flutter analyze --no-pub reported no issues. |
| Host automated tests | Passed. flutter test --no-pub completed 13 tests. |
| Acceptance links | Automated checks exercise account/profile, owner isolation, schedule boundaries, tasks, goal statuses/history, reminder coordination, budgets, expenses, filtering, dashboard and persistence. |
| Data store | Tested against real SQLite, including reopening a file. |
| Credential derivation | Host test verified randomized salts and matching/rejected passwords using the Dart implementation. Android uses its native worker with the same format and parameters. |
| Android notification adapter | Controller scheduling and cancellation passed with a fake gateway. Actual background delivery requires Android notification permission and device verification. |

| Android package | Passed. Gradle assembleDebug succeeded with Flutter 3.50.1. apksigner verified the development signature. Manifest declares API 26 minimum, API 36 target and ARM64, ARMv7 and x86-64 support. |

The Android 35 emulator appeared on ADB but did not respond reliably to shell commands. Installing the signed APK on the emulator timed out. Manual cases M-01–M-06, including actual notification delivery and device timing, are therefore recorded as **not run on device**. Host SQLite and view tests provide the separate automated evidence above.

## Source Repository

The complete source is in the private [Personal Assistant coursework repository](https://github.com/0xlegacy52/personal-assistant-course-project). The submitted ZIP also carries a source snapshot, so reviewers can inspect it while the repository owner arranges access.
