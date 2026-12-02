## Purpose and evidence

The seven-page Fall 2026 V1 project brief is the scenario and grading source. This report records two activities performed on that source. It keeps brief statements, derived needs and owner decisions distinguishable through their references in the SRS.

No respondents, interviews, surveys, recordings or datasets were used. The student in the walkthrough is a constructed example. Names and identifiers on the cover identify the development team only.

## Technique 1 — Document Analysis

**Why this technique.** The brief specifies the required outcomes and deliverables. Reviewing it clause by clause prevents a modeling or submission rule from being mistaken for behavior of the application.

**Target stakeholders.** Individual users and university students are the intended users represented by the product scenario. The course evaluator is the intended stakeholder for phase format, diagram and testing requirements. These are stakeholder categories represented in the document.

| Brief location | Extracted need | Recorded output |
| :----------------- | :------------------------------------- | :----------------------------------- |
| Page 1 §1 | Private account and editable profile | FR-01–03 and signed-in workspace boundary |
| Page 1 §2 | Appointments, task classification and warnings | FR-04–06 and conflict confirmation |
| Page 2 §§3–4 | Goal progress and event reminders | FR-07–08 and Android secondary actor |
| Page 2 §5 | Manual expenses, budget status and spending alerts | FR-09–11, local entry and no bank interface |
| Page 2 §6 | Dashboard and filtered summaries | FR-12–13 and filter dimensions refined in the walkthrough |
| Pages 3–7 | Modeling, traceability, MVC and working prototype | SRS Sections 1–14, editable UML, manual and automated verification |

The permit/fine examples on page 7 are examples of business logic from another domain. Product coverage was checked against pages 1–2.

## Technique 2 — Scenario Walkthrough

**Why this technique.** Simulating an end-to-end journey exposes missing decisions about chronology, permissions, validation and exceptions that do not appear in a list of features.

**Target stakeholders.** A representative university student is the walkthrough persona. The Android notification service is considered at the reminder boundary. The walkthrough was performed by the analysts using a constructed scenario.

| Constructed step | Questions examined | Resulting decision |
| :------------------------- | :----------------------------- | :--------------------------------- |
| Create an account, sign in and switch accounts | Is the email unique? Can the second account access the first account's goal? | Normalize the email and scope reads and writes to the owner. A-01–02, AT-01–03 |
| Add classes, events and deadlines | Does meeting at an interval endpoint count? What if a deadline shares a day with a class? | Use half-open time intervals and a separate task workload rule. A-03–05, AT-06A/B |
| Update a reading goal | How does a goal become complete? What should the summary show after a later change? | Keep an integer percentage and timestamped status snapshots. A-06, AT-07 |
| Request a reminder with notifications disabled | Does the event disappear? How can it be scheduled again? | Save the event, show permission status and offer retry. A-07, AT-08 |
| Correct an expense near a threshold | Do the boundary dates count? Does every edit trigger another alert? | Include both dates, calculate by category and alert on upward crossing. A-08–09, AT-09–12 |
| Open the dashboard and change summary filters | Which records are current? What happens with no matches? | Define the seven-day window and status filters and give empty states. A-10, AT-12–13 |

## Outcome and validation limits

The activities yielded 12 user requirements, 15 functional requirements, 6 nonfunctional requirements, 11 operational assumptions and 4 project constraints. See SRS Sections 5–7 for the rationale and traceability. User preferences such as the default budget threshold remain owner decisions. The acceptance suite validates that the prototype follows those decisions.
