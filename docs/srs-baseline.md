## Section 1 — Introduction

University students coordinate lectures, personal appointments, assignment deadlines, social events, study goals and day-to-day expenses. Separate notes, calendars and spreadsheets make conflicts, unfinished tasks and remaining budgets hard to see together. Personal Assistant gives an individual a private workspace for these records and a dashboard for deciding what to do next. The same workflow is available to other individual users.

The project brief, Fall 2026 V1, pages 1–2, is the source for the product scenario. Pages 3–7 define the coursework deliverables. Phase 1 specifies the system, Phase 2 models and verifies the specification, and Phase 3 demonstrates the design in a working prototype.

## Section 2 — Scope

### In scope

- Local account registration, sign-in, sign-out, editable display name and password change.
- Appointment and task management, a chronological appointment list, visible task priorities and statuses, and warnings for overlapping commitments or clustered deadlines.
- Goal management, percentage progress and a dated progress history. Event management with optional device notifications.
- Budgets with a period and optional category. Manual expense entry, review, correction and removal. Period and category totals, remaining balances and spending alerts.
- A dashboard for upcoming appointments and events, pending tasks, active goals and current budgets. Date and category filters for financial summaries and date and status filters for goal history.

### Outside scope

Bank integration, payments, import of real transactions, external calendars, location tracking, recurring items, reminders to other people, server accounts, cloud sync, shared records and university administration are outside this release. The Android notification service handles delivery. The app requests scheduling and reports the outcome of that request.

## Section 3 — Stakeholders

| Stakeholder | Need, interaction and boundary |
| :-------------------- | :------------------------------------------------------------- |
| Personal user | Primary actor. Registers and manages only their own plans, goals and finances. |
| University student | A representative personal user coordinating deadlines, schedule and expenses. The student has the same interactions and permissions as any personal user. |
| Android notification service | Secondary actor. Accepts schedule and cancellation requests subject to system settings and delivers notifications. |
| Course evaluator | Reviews the report, prototype and evidence. The evaluator has no administrative access to personal records. |
| Student development team | Maintains requirements and implementation, chooses and justifies rules, and runs the verification plan. No admin role is needed in the running prototype. |

## Section 4 — Abbreviations and Glossary

| Term | Meaning in this project |
| :-------------------- | :------------------------------------------------------------- |
| Acceptance criteria / AT | Observable conditions / a case that checks them. |
| Account owner | Local signed-in account authorized to access the associated records. |
| Authentication / authorization | Checking credentials / checking permission to access a record. |
| Budget / threshold | Spending allowance and the percentage at which an early alert is produced. |
| Commitment | An appointment or event with a start and an end. |
| CRUD | Create, read, update and delete. |
| EGP | Egyptian pound. An integer minor unit represents one hundredth of a pound. |
| Elicitation | Techniques used to identify and clarify needs and constraints. |
| FR / NFR / UR | Functional requirement / nonfunctional requirement / user requirement. |
| Guard | Condition on a UML decision edge or transition. |
| Half-open interval | An interval that includes its start and excludes its end, written as [start, end). |
| Local reminder | A notification scheduled with the operating system for this device. |
| MVC | Model–View–Controller, separating stored/domain data, UI and coordination. |
| PBKDF2 / salt | Password derivation function / random value stored with a derived credential. |
| RTM / SRS | Requirements Traceability Matrix / Software Requirements Specification. |
| SOLID | Five design guidelines for focused responsibilities, extension, substitutability, narrow interfaces and abstraction. |
| SQLite | Local relational database used by the prototype. |
| UML / UC | Unified Modeling Language / Use Case. |
| UTC | Coordinated Universal Time used to store timed commitments and log timestamps. |

## Section 5 — Assumptions and Constraints

### 5.1 Operational rules and rationale

| ID | Rule | Rationale |
| :------ | :---------------------------------------- | :---------------------------------- |
| A-01 | A local account has a display name and one email identifier, trimmed and compared without case distinctions. Passwords are 10–128 characters. Changing the password requires the old one. Closing and relaunching the app requires sign-in. | Keeps the prototype self-contained and avoids unverified contact workflows. |
| A-02 | Every business record, progress entry, budget alert and reminder request belongs to a local account. | Implements the privacy boundary requested in the brief. |
| A-03 | Commitments use start and end instants with the end strictly after the start. The device presents them in local time. Tasks, budget bounds and expenses use local calendar dates. | Separates scheduling from day-based reporting. |
| A-04 | A commitment conflicts when start A < end B and start B < end A. Touching intervals are allowed. Conflict checks ignore the edited item itself. | Avoids false warnings for back-to-back commitments. |
| A-05 | Tasks have Low, Medium or High priority and Not Started, In Progress or Completed status. Not Started and In Progress count as pending. A pending task warns on the same due date as another pending task or any overlapping calendar day of a commitment. Warnings let the owner return to the form or explicitly continue. | Lets users keep legitimate overlapping plans and keeps the rules reproducible. |
| A-06 | Goals have integer progress from 0 to 100 and Active, Paused or Completed status. At 100 the goal becomes Completed. Lowering a completed goal reopens it unless the user selects Paused. Creation and progress/status changes record a snapshot. Deleting the goal removes its history. | Supports filtered history without ambiguous progress units or orphaned records. |
| A-07 | Reminders are optional offsets of 1–10,080 minutes. A past reminder, missing permission or failed scheduling does not discard the event. Future reminders can be retried. Inexact Android delivery may occur later than the requested time. The notification text is generic to protect event details on shared devices. | Keeps reminders feasible using local OS services and aligns storage with user intent. |
| A-08 | Budgets specify an inclusive date interval, positive EGP amount, optional category, and threshold 1–100 percent. Default is 80 percent. Expense category must be one of Food, Transport, Education, Housing, Health, Entertainment or Other. Separate overlapping budgets may each include the same expense. | Makes calculation repeatable. One expense is still counted once in an overall financial summary. |
| A-09 | Remaining equals budget less matching spending and may be negative. Threshold triggers at or above the selected percentage, and overrun triggers strictly above the budget amount. An alert is logged for each upward crossing, including changes due to edits. It can recur after dropping below the condition. | Avoids repeated alerts while spending stays above the same boundary. |
| A-10 | The dashboard shows unended commitments during today and the next six days, ending at midnight at the start of the eighth day, pending tasks, active goals and budgets that cover today. Goal status filters apply to the saved historical status. | Defines an explicit time window and meaningful historical filtering. |
| A-11 | Use synthetic test records. Users type their own real data after installing the app. No real transactions, dates, accounts or participant responses were collected for this specification. | Makes the basis of each report and acceptance example reproducible. |

### 5.2 Environment and interface constraints

- **C-01** An Android device or emulator hosts the app and its private SQLite file. Android notification settings control delivery. No Internet is required for using the installed prototype.
- **C-02** English interface with Unicode input and display. Supported date-picker years are 1900–2200. Title and display name are limited to 100 characters, descriptions to 500, and positive amounts to nine integer digits and two decimal places.
- **C-03** Authentication uses a versioned salted hash in the application database. Device compromise, rooted-device access and OS-level data encryption are outside prototype verification. OS backup is disabled for this app.
- **C-04** The report includes the required PDF sections, editable UML and a Phase 3 source repository handoff. The prototype runs the Personal Assistant workflows described on brief pages 1–2. The permit/fine example on page 7 is unrelated to that scenario.

## Section 6 — User Requirements

| ID | Stakeholder need |
| :------- | :----------------------------------------------------------------------- |
| UR-01 | As a personal user, I can register and sign in so I can use my own workspace. |
| UR-02 | As a personal user, I can edit my profile and change my password. |
| UR-03 | As a personal user, I can see and change only my own data. |
| UR-04 | As a student, I can organize appointments and see them in chronological order. |
| UR-05 | As a student, I can track assignment due dates, priorities and completion. |
| UR-06 | As a personal user, I can decide whether a flagged schedule conflict is acceptable. |
| UR-07 | As a personal user, I can update a goal and look back at changes to its progress. |
| UR-08 | As a personal user, I can manage events and ask my device to remind me. |
| UR-09 | As a personal user, I can set a budget and maintain records of the expenses I enter manually. |
| UR-10 | As a personal user, I can see what remains and be alerted before or when I overspend. |
| UR-11 | As a personal user, I can see today's workspace and filter progress and financial history. |
| UR-12 | As the Android notification service, I receive a future instant and stable numeric notification ID, or a cancellation request. |

## Section 7 — System Requirements

### 7.1 Functional requirements

| ID | The system shall… | Basis |
| :------ | :--------------------------------------------------------- | :---------------------- |
| FR-01 | Create a local account from a valid unique email, display name and valid password, reject case-insensitive duplicates, authenticate correct credentials, and clear the session at sign-out. | Brief p.1 §1, A-01, UR-01 |
| FR-02 | Let the current user view email and display name, update the name and replace the password only after validating the current password. | Brief p.1 §1, A-01, UR-02 |
| FR-03 | Scope every read and write for personal records to the current account. A foreign or missing record ID shall produce no disclosure or change. | Brief p.1 §1, A-02, UR-03 |
| FR-04 | Create, modify, delete and list appointments with a title, date-time interval and optional details. Sort the list by start time. | Brief p.1 §2, A-03, UR-04 |
| FR-05 | Create, modify, delete and list tasks with title, due date, priority and status. Display status and derive overdue for unfinished tasks whose due date has passed. | Brief p.1 §2, A-05, UR-05 |
| FR-06 | Warn on overlapping appointments/events and on workload collisions when saving a pending task. Stop that save until the owner confirms or revises. Adjacent commitments shall not warn. | Brief p.1 §2, A-04–A-05, UR-06 |
| FR-07 | Create, modify and delete goals, show percentage and lifecycle status, and record time-stamped progress/status entries. | Brief p.2 §3, A-06, UR-07 |
| FR-08 | Create, modify, delete and list events. Configure, reschedule or cancel their reminder and display scheduling state. Keep the event when OS scheduling is unsuccessful. | Brief p.2 §4, A-07, UR-08/12 |
| FR-09 | Create, modify and delete positive budgets for inclusive periods, with an optional category and configurable alert percentage. | Brief p.2 §5, A-08, UR-09 |
| FR-10 | Record, list, correct and remove positive expenses by date and category with optional description. | Brief p.2 §5, A-08, UR-09 |
| FR-11 | Show spending and signed remaining balance per budget, log threshold and exceeded alerts when the respective conditions become true, and avoid duplicates until a new crossing. | Brief p.2 §5, A-08–A-09, UR-10 |
| FR-12 | Show financial totals filtered by inclusive date range and optional category and goal history filtered by inclusive date range and optional saved status. | Brief p.2 §6, A-10, UR-11 |
| FR-13 | On sign-in, show unended appointments and events for the next seven calendar days including today, pending tasks, active goals and budgets covering today. | Brief p.2 §6, A-10, UR-11 |
| FR-14 | Reject invalid dates, amounts, progress, reminder offsets and end-before-start inputs before storage, preserving the last valid record. | Derived from scenario, A-03/06–08, C-02 |
| FR-15 | Restore the owner's saved records after application restart and keep goal changes, budget alerts and pending reminder work aligned with the underlying record on write. | Derived from brief p.7, A-02/06–09 |

### 7.2 Nonfunctional requirements

| ID | Attribute and measurable acceptance condition |
| :------- | :-------------------------------------------------------------------------- |
| NFR-01 | **Security.** A local file query finds a versioned PBKDF2-HMAC-SHA-256 credential with an independent random salt per account. Text passwords never enter SQLite. A two-account test cannot read or change the other owner's data. |
| NFR-02 | **Integrity.** An invalid or unconfirmed save leaves the prior record unchanged. A recorded expense and its threshold effect commit together. Money arithmetic is verified to one piastre. |
| NFR-03 | **Availability.** Successful editing and local summaries remain available in airplane mode. Denied notification permission keeps the event and displays its status. |
| NFR-04 | **Usability.** From the dashboard the user can reach the expense form in one tap. The task list exposes status in text. An invalid form presents a visible action message without discarding inputs. |
| NFR-05 | **Performance target.** On the evaluation Android device, with 100 records across all modules and up to 200 history/alert entries, 9 of 10 returning dashboard opens and simple record saves should finish within two seconds after user action, excluding OS permission dialogs and password derivation. Record the test device and actual measurements before claiming a pass. |
| NFR-06 | **Maintainability.** The prototype passes static analysis and automated acceptance tests. Store, controller, domain and Android adapters can be located independently, and the test suite can replace the notification adapter. |

### 7.3 Requirements Traceability Matrix

| FR | Use Cases | Acceptance tests |
| :-------- | :--------------------------------------- | :------------------ |
| FR-01 | UC-01 Account access | AT-01 |
| FR-02 | UC-02 Maintain profile | AT-02 |
| FR-03 | UC-02 to UC-11, as signed-in operations | AT-03 |
| FR-04 | UC-03 Manage appointments | AT-04 |
| FR-05 | UC-04 Manage tasks | AT-05 |
| FR-06 | UC-03, UC-04, UC-06, UC-12 Confirm warning | AT-06A, AT-06B |
| FR-07 | UC-05 Manage goals | AT-07 |
| FR-08 | UC-06 Manage events and reminders | AT-08 |
| FR-09 | UC-07 Manage budgets | AT-09 |
| FR-10 | UC-08 Manage expenses | AT-10 |
| FR-11 | UC-07, UC-08, UC-11 Dashboard, UC-13 Evaluate budget | AT-11, AT-11B |
| FR-12 | UC-09 Financial summary, UC-10 Goal summary | AT-12, AT-07 |
| FR-13 | UC-11 View dashboard | AT-13 |
| FR-14 | UC-03 to UC-08, via input validation | AT-14 |
| FR-15 | UC-01/03–08, through local storage and reopening | AT-15 |

FR-03, FR-14 and FR-15 constrain multiple use cases and are verified through those flows. Signed-in checks and persistence are internal steps. They do not represent additional user choices.
