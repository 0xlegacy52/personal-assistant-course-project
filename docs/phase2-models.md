## Section 8 — Use Case Diagram

The system boundary encloses the interactions supported by the Android app. A signed-in Personal User owns the workspace. A university student is a target persona with the same permissions. The Android Notification Service is a supporting actor attached to event reminder scheduling. The evaluator has no runtime administrative role.

![UML use case diagram](../uml/rendered/01-use-cases.svg){height=19.8cm}

The «extend» relationship uses UC-12 only when a conflict is detected during a save. Managing budgets and expenses «include» UC-13 when a change affects budget evaluation. Actor generalization would add no behavior here because student and other personal users have identical associations.

## Section 9 — Use Case Specifications

Each signed-in case uses the identity resolved by UC-01. Rejected validation and canceled confirmation leave previously stored data unchanged.

{{USE_CASES}}

## Section 10 — Acceptance Test Plan

All account, schedule and financial values below are synthetic. Each case names the initial conditions, action and observable result. Phase 3 records what actually ran.

{{ACCEPTANCE_TESTS}}

## Section 11 — Class Diagram

Domain records are immutable. Appointment and Event specialize Commitment, which specializes Record. Each record serializes its own fields. The controller coordinates validation, conflict checks and write transactions, and operates through two platform interfaces. The SQLite snapshot returns only the requested owner's data, including progress and budget alerts.

![UML class diagram](../uml/rendered/02-class.svg){height=19.8cm}

The model presents the public operations relevant to the core paths. Private screen state and framework classes are omitted. All diagram classes are related to at least one other class.

## Section 12 — Sequence Diagrams

### SD-01 — Register and sign in

![Registration and sign-in](../uml/rendered/03-sequence-account.svg){width=91%}

### SD-02 — Save a commitment with conflict handling

![Commitment save](../uml/rendered/04-sequence-schedule.svg){width=91%}

### SD-03 — Record goal progress

![Goal progress](../uml/rendered/05-sequence-goal.svg){width=91%}

### SD-04 — Save an event and schedule its reminder

![Event reminder](../uml/rendered/06-sequence-reminder.svg){width=91%}

### SD-05 — Save an expense and evaluate budgets

![Expense and alerts](../uml/rendered/07-sequence-expense.svg){width=91%}

## Section 13 — Activity Diagrams

### AD-01 — Access the workspace

![Account access activity](../uml/rendered/08-activity-account.svg){width=83%}

### AD-02 — Resolve a schedule conflict

![Conflict activity](../uml/rendered/09-activity-conflict.svg){width=83%}

### AD-03 — Change a goal

![Goal activity](../uml/rendered/10-activity-goal.svg){width=83%}

### AD-04 — Record an expense

![Expense activity](../uml/rendered/11-activity-budget.svg){width=83%}

### AD-05 — Review filtered summaries

![Summary activity](../uml/rendered/12-activity-summary.svg){width=83%}

Each flow has entry and termination nodes and labeled decisions. The budget flow uses a repeat loop because updated totals and threshold checks depend on the same transaction. The summary activity separates user and system lanes. These paths are sequential in the implementation and do not require fork/join nodes.

## Section 14 — State Transition Diagrams

### ST-01 — Task lifecycle

![Task states](../uml/rendered/13-state-task.svg){width=85%}

### ST-02 — Goal lifecycle

![Goal states](../uml/rendered/14-state-goal.svg){width=85%}

### ST-03 — Budget alert conditions

![Budget alert states](../uml/rendered/15-state-budget.svg){width=88%}

A budget alert state describes the evaluated spending condition. Its persistent history tracks threshold and overrun crossings individually. A single expense can enter Exceeded from Below Threshold and create both alerts.

## Conflict Resolution and Priorities

**Technique.** A decision matrix compared alternatives based on brief coverage, privacy, ability to test the rule, and feasibility for a local coursework prototype. Explicit scope and ownership requirements took priority. The alternatives derive from ambiguous behavior in the brief and the constructed walkthrough.

| Issue | Alternatives | Decision and validation |
| :--------------------- | :--------------------- | :--------------------------------------- |
| Overlap handling | Block the save, warn, or accept silently | Warn and request confirmation. Preserves user control and the required alert. AT-06A/B. |
| Goal measurement | Free text, per-goal units, or percentage | Integer percentage plus history. Makes completion and filter results reproducible. AT-07. |
| Threshold defaults | Fixed cutoff or per-budget cutoff | Configurable cutoff, default 80 percent. Early alert and exceeded remain separate. AT-11/11B. |
| Reminder permission | Reject event or keep it with status | Keep the saved event and offer retry. AT-08. |
| Delivery architecture | Remote account, external calendars, or local device | Local SQLite and Android notifications. This covers the scenario with a smaller data boundary. AT-03/08/15. |

All listed FRs are in scope for the prototype. When sequencing development, account isolation and persistence come first, followed by domain updates and then dependent alerts and summaries.
