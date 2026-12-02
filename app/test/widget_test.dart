import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_assistant/controller.dart';
import 'package:personal_assistant/model.dart';
import 'package:personal_assistant/platform.dart';
import 'package:personal_assistant/store.dart';
import 'package:personal_assistant/views.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class TestHasher implements PasswordHasher {
  @override
  Future<String> hash(String password) async => 'test-only:$password';
  @override
  Future<bool> matches(String password, String stored) async =>
      stored == await hash(password);
}

class TestReminders implements ReminderGateway {
  final scheduled = <int, DateTime>{};
  bool allowed = true;
  @override
  Future<ReminderState> apply(
    ReminderJob job, {
    required bool askPermission,
  }) async {
    scheduled.remove(job.eventId);
    if (job.at == null) return ReminderState.scheduled;
    if (!allowed) return ReminderState.permissionRequired;
    scheduled[job.eventId] = job.at!;
    return ReminderState.scheduled;
  }
}

const password = 'A good test password';
const nextPassword = 'A different test password';
final now = DateTime(2026, 12, 2, 12);
const day = '2026-12-02';

void main() {
  sqfliteFfiInit();
  late SqlStore store;
  late WorkspaceController c;
  late TestReminders reminder;
  setUp(() async {
    store = await SqlStore.open(databaseFactoryFfi, inMemoryDatabasePath);
    reminder = TestReminders();
    c = WorkspaceController(store, TestHasher(), reminder, clock: () => now);
  });
  tearDown(() async {
    c.dispose();
    await store.close();
  });
  Future<void> account([String email = 'alex@example.test']) async {
    await c.register(email, 'Alex', password);
    await c.signIn(email, password);
  }

  test('AT-01, AT-02: registration, case-insensitive uniqueness, sign-in, profile and password change', () async {
    await expectLater(
      c.register('invalid', 'Alex', password),
      throwsA(isA<RuleException>()),
    );
    await c.register('Alex@Example.test', 'Alex', password);
    await expectLater(
      c.register('alex@example.test', 'Another', password),
      throwsA(isA<RuleException>()),
    );
    await c.signIn('ALEX@example.test', password);
    await c.updateProfile('أليكس');
    expect(c.account!.name, 'أليكس');
    await expectLater(
      c.changePassword('wrong password', nextPassword),
      throwsA(isA<RuleException>()),
    );
    await c.changePassword(password, nextPassword);
    c.signOut();
    await expectLater(
      c.signIn('alex@example.test', password),
      throwsA(isA<RuleException>()),
    );
    await c.signIn('alex@example.test', nextPassword);
    expect(c.account!.name, 'أليكس');
  });

  test(
    'AT-03: second account cannot list, edit or delete first owner records',
    () async {
      await account();
      await c.save(const Goal(0, 'Private goal', 20, GoalStatus.active));
      final goal = c.workspace.of<Goal>().single;
      c.signOut();
      expect(c.workspace.records, isEmpty);
      await account('other@example.test');
      expect(c.workspace.records, isEmpty);
      await expectLater(
        c.save(Goal(goal.id, 'Other', 30, GoalStatus.active)),
        throwsA(isA<RuleException>()),
      );
      await expectLater(c.remove(goal), throwsA(isA<RuleException>()));
      c.signOut();
      await c.signIn('alex@example.test', password);
      expect(c.workspace.of<Goal>().single.title, 'Private goal');
    },
  );

  test('AT-04 and AT-06A: adjacent intervals pass, overlap requires confirmation, edit and delete', () async {
    await account();
    final first = Appointment(
      0,
      'Meeting',
      now,
      now.add(const Duration(hours: 1)),
      '',
    );
    final id = await c.save(first);
    await c.save(
      Event(
        0,
        'Workshop',
        first.end,
        first.end.add(const Duration(hours: 1)),
        '',
        null,
      ),
    );
    final overlap = Appointment(
      id,
      'Longer meeting',
      now,
      now.add(const Duration(hours: 2)),
      '',
    );
    await expectLater(c.save(overlap), throwsA(isA<ConflictWarning>()));
    expect(c.workspace.of<Appointment>().single.title, 'Meeting');
    await c.save(overlap, confirmed: true);
    await c.remove(c.workspace.of<Appointment>().single);
    expect(c.workspace.of<Appointment>(), isEmpty);
  });

  test(
    'AT-05 and AT-06B: task priority, status, and same-day workload',
    () async {
      await account();
      await c.save(
        Appointment(0, 'Class', now, now.add(const Duration(hours: 1)), ''),
      );
      const pending = Task(
        0,
        'Assignment',
        day,
        Priority.high,
        TaskStatus.inProgress,
      );
      await expectLater(c.save(pending), throwsA(isA<ConflictWarning>()));
      final id = await c.save(pending, confirmed: true);
      await expectLater(
        c.save(
          const Task(0, 'Other task', day, Priority.low, TaskStatus.notStarted),
        ),
        throwsA(isA<ConflictWarning>()),
      );
      await c.save(
        Task(id, 'Assignment', day, Priority.high, TaskStatus.completed),
      );
      expect(c.workspace.of<Task>().single.pending, isFalse);
    },
  );

  test(
    'AT-07: completion, reopening, status filter, and progress history',
    () async {
      await account();
      final id = await c.save(const Goal(0, 'Read', 25, GoalStatus.active));
      await c.save(Goal(id, 'Read', 100, GoalStatus.active));
      expect(c.workspace.of<Goal>().single.status, GoalStatus.completed);
      await c.save(Goal(id, 'Read', 75, GoalStatus.completed));
      expect(c.workspace.of<Goal>().single.status, GoalStatus.active);
      expect(
        c.workspace.goalHistory(day, day, GoalStatus.completed).single.percent,
        100,
      );
      expect(
        c.workspace.goalHistory('2026-12-01', '2026-12-01', null),
        isEmpty,
      );
    },
  );

  test('AT-08: event survives denied permission, retry schedules, edit updates, delete cancels', () async {
    await account();
    reminder.allowed = false;
    final start = now.add(const Duration(hours: 3));
    final id = await c.save(
      Event(0, 'Event', start, start.add(const Duration(hours: 1)), '', 30),
    );
    expect(c.workspace.of<Event>().single.id, id);
    expect(c.workspace.reminders[id], ReminderState.permissionRequired);
    reminder.allowed = true;
    await c.retryReminders();
    expect(
      reminder.scheduled[id],
      start.subtract(const Duration(minutes: 30)).toUtc(),
    );
    await c.save(
      Event(id, 'Event', start, start.add(const Duration(hours: 1)), '', 45),
    );
    expect(
      reminder.scheduled[id],
      start.subtract(const Duration(minutes: 45)).toUtc(),
    );
    await c.remove(c.workspace.of<Event>().single);
    expect(reminder.scheduled, isEmpty);
  });

  test('AT-09, AT-10, AT-11: budget scope, exact threshold, overrun, reconciliation and deduplication', () async {
    await account();
    const budget = Budget(
      0,
      'Food',
      '2026-12-01',
      '2026-12-31',
      10000,
      80,
      Category.food,
    );
    await c.save(budget);
    await c.save(const Expense(0, day, 8500, Category.transport, ''));
    final id = await c.save(const Expense(0, day, 8000, Category.food, ''));
    expect(c.workspace.spent(budget), 8000);
    expect(c.workspace.alerts.map((item) => item.kind), [AlertKind.threshold]);
    await c.save(Expense(id, day, 10000, Category.food, ''));
    expect(c.workspace.alerts.length, 1);
    await c.save(Expense(id, day, 10001, Category.food, ''));
    expect(c.workspace.alerts.map((item) => item.kind), [
      AlertKind.exceeded,
      AlertKind.threshold,
    ]);
    expect(budget.amount - c.workspace.spent(budget), -1);
    await c.save(Expense(id, day, 10100, Category.food, ''));
    expect(c.workspace.alerts.length, 2);
    await c.remove(
      c.workspace.of<Expense>().firstWhere((item) => item.id == id),
    );
    expect(c.workspace.spent(budget), 0);
    await c.save(const Expense(0, day, 8000, Category.food, ''));
    expect(c.workspace.alerts.length, 3);
  });

  test('AT-11B: one expense can cross both alert boundaries', () async {
    await account();
    await c.save(const Budget(0, 'Month', day, day, 10000, 80, null));
    await c.save(const Expense(0, day, 12000, Category.other, ''));
    expect(c.workspace.alerts.map((entry) => entry.kind).toSet(), {
      AlertKind.threshold,
      AlertKind.exceeded,
    });
  });

  test('AT-12: financial summary includes both boundary dates and applies category', () async {
    await account();
    await c.save(const Expense(0, '2026-12-01', 100, Category.food, ''));
    await c.save(const Expense(0, '2026-12-02', 202, Category.transport, ''));
    await c.save(const Expense(0, '2026-12-03', 303, Category.food, ''));
    await c.save(const Expense(0, '2026-12-04', 404, Category.food, ''));
    final result = c.workspace.expenses(
      '2026-12-01',
      '2026-12-03',
      Category.food,
    );
    expect(result.fold(0, (sum, entry) => sum + entry.amount), 403);
  });

  test('AT-14: invalid edits leave last valid record intact', () async {
    await account();
    final id = await c.save(const Expense(0, day, 1499, Category.other, ''));
    await expectLater(
      c.save(Expense(id, '2026-02-31', 1499, Category.other, '')),
      throwsA(isA<RuleException>()),
    );
    expect(() => parseMoney('1.003'), throwsA(isA<RuleException>()));
    expect(c.workspace.of<Expense>().single.date, day);
    expect(parseMoney('14.99'), 1499);
  });

  test(
    'AT-15: data persists across closing and reopening a real SQLite file',
    () async {
      final folder = await Directory.systemTemp.createTemp('assistant-sqlite-');
      final path = '${folder.path}/workspace.sqlite';
      try {
        final first = await SqlStore.open(databaseFactoryFfi, path);
        final owner = await first.createAccount(
          'persist@example.test',
          'Persist',
          'test-only',
        );
        await first.mutate(
          owner.id,
          (writer) => writer.save(
            const Task(0, 'Saved', day, Priority.medium, TaskStatus.inProgress),
          ),
        );
        await first.close();
        final second = await SqlStore.open(databaseFactoryFfi, path);
        try {
          expect(
            (await second.snapshot(owner.id)).of<Task>().single.title,
            'Saved',
          );
        } finally {
          await second.close();
        }
      } finally {
        await folder.delete(recursive: true);
      }
    },
  );

  test(
    'NFR-01: production credentials use independent salts and verify correctly',
    () async {
      final hasher = Pbkdf2Hasher();
      final first = await hasher.hash(password);
      final second = await hasher.hash(password);
      expect(first, isNot(second));
      expect(first, isNot(contains(password)));
      expect(await hasher.matches(password, first), isTrue);
      expect(await hasher.matches(nextPassword, first), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'AT-13: dashboard shows signed-in workspace and navigates to expense editor',
    (tester) async {
      await tester.runAsync(() async {
        await account();
        await c.save(
          const Task(
            0,
            'Submit draft',
            day,
            Priority.high,
            TaskStatus.inProgress,
          ),
        );
      });
      await tester.pumpWidget(MaterialApp(home: Home(controller: c)));
      expect(find.text('Hello, Alex'), findsOneWidget);
      expect(find.text('Pending tasks'), findsOneWidget);
      await tester.tap(find.text('Log expense'));
      await tester.pumpAndSettle();
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.text('Amount (EGP)'), findsOneWidget);
    },
  );
}
