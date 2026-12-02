import 'package:flutter/foundation.dart';

import 'model.dart';
import 'store.dart';

class ConflictWarning implements Exception {
  const ConflictWarning(this.messages);
  final List<String> messages;
}

class WorkspaceController extends ChangeNotifier {
  WorkspaceController(
    this.store,
    this.hasher,
    this.reminders, {
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;
  final SqlStore store;
  final PasswordHasher hasher;
  final ReminderGateway reminders;
  final DateTime Function() clock;
  Account? _account;
  Workspace _workspace = Workspace.empty;
  bool _busy = false;

  Account? get account => _account;
  Workspace get workspace => _workspace;
  bool get busy => _busy;

  Future<T> _run<T>(Future<T> Function() action) async {
    if (_busy) {
      throw const RuleException('Wait for the current action to finish.');
    }
    _busy = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Account _owner() =>
      _account ?? (throw const RuleException('Sign in to continue.'));
  String _name(String input) {
    final result = input.trim();
    if (result.isEmpty || result.length > 100) {
      throw const RuleException('Enter a name or title up to 100 characters.');
    }
    return result;
  }

  String _email(String input) => input.trim().toLowerCase();
  void _password(String input) {
    if (input.length < 10 || input.length > 128) {
      throw const RuleException('Use 10 to 128 characters for your password.');
    }
  }

  Future<void> register(String email, String name, String password) =>
      _run(() async {
        if (_account != null) throw const RuleException('Sign out first.');
        final address = _email(email);
        if (address.length > 254 ||
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
          throw const RuleException('Enter a valid email address.');
        }
        final displayName = _name(name);
        _password(password);
        await store.createAccount(
          address,
          displayName,
          await hasher.hash(password),
        );
      });

  Future<void> signIn(String email, String password) => _run(() async {
    if (_account != null) throw const RuleException('Sign out first.');
    const denied = RuleException('Email or password is incorrect.');
    if (password.length < 10 || password.length > 128) throw denied;
    final entry = await store.credentials(_email(email));
    if (entry == null || !await hasher.matches(password, entry.credential)) {
      throw denied;
    }
    _workspace = await store.snapshot(entry.account.id);
    _account = entry.account;
    await _syncReminders(entry.account.id);
    _workspace = await store.snapshot(entry.account.id);
  });

  void signOut() {
    if (_busy) return;
    _account = null;
    _workspace = Workspace.empty;
    notifyListeners();
  }

  Future<void> updateProfile(String name) => _run(() async {
    _account = await store.rename(_owner(), _name(name));
  });

  Future<void> changePassword(String current, String next) => _run(() async {
    final user = _owner();
    _password(next);
    final entry = await store.credentials(user.email);
    if (entry == null ||
        current.length > 128 ||
        !await hasher.matches(current, entry.credential)) {
      throw const RuleException('Current password is incorrect.');
    }
    if (current == next) {
      throw const RuleException('Choose a different password.');
    }
    await store.replaceCredential(
      user.id,
      entry.credential,
      await hasher.hash(next),
    );
  });

  static bool isDate(String input) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) return false;
    final date = DateTime.tryParse(input);
    return date != null && date.year > 0 && dateKey(date) == input;
  }

  Record _validate(Record input) {
    if (input is! Expense) _name(input.title);
    if (input case Commitment(:final start, :final end, :final note)) {
      if (!start.isBefore(end)) {
        throw const RuleException('End time must be later than start time.');
      }
      if (note.length > 500) {
        throw const RuleException('Keep details to 500 characters.');
      }
    }
    if (input is Event &&
        input.reminderMinutes != null &&
        (input.reminderMinutes! < 1 || input.reminderMinutes! > 10080)) {
      throw const RuleException(
        'Enter a reminder from 1 to 10,080 minutes before the event.',
      );
    }
    if (input is Task && !isDate(input.due)) {
      throw const RuleException('Choose a valid task date.');
    }
    if (input is Goal) {
      if (input.progress < 0 || input.progress > 100) {
        throw const RuleException('Goal progress must be 0 to 100%.');
      }
      final status = input.progress == 100
          ? GoalStatus.completed
          : input.status == GoalStatus.completed
          ? GoalStatus.active
          : input.status;
      return Goal(input.id, input.title, input.progress, status);
    }
    if (input is Budget &&
        (!isDate(input.from) ||
            !isDate(input.to) ||
            input.from.compareTo(input.to) > 0 ||
            input.amount < 1 ||
            input.amount > 99999999999 ||
            input.threshold < 1 ||
            input.threshold > 100)) {
      throw const RuleException(
        'Check the budget period, amount and threshold (1 to 100%).',
      );
    }
    if (input is Expense &&
        (!isDate(input.date) ||
            input.amount < 1 ||
            input.amount > 99999999999 ||
            input.note.length > 500)) {
      throw const RuleException(
        'Check the expense date, amount and description.',
      );
    }
    return input;
  }

  List<String> _conflicts(Record input, List<Record> records) {
    final others = records.where((entry) => entry.id != input.id);
    return switch (input) {
      Commitment() =>
        others
            .whereType<Commitment>()
            .where(input.overlaps)
            .map(
              (entry) =>
                  'Overlaps ${entry.kind.label.toLowerCase()} “${entry.title}”.',
            )
            .toList(),
      Task(pending: true) => others.expand<String>((entry) {
        if (entry is Task && entry.pending && entry.due == input.due) {
          return ['Same due date as “${entry.title}”.'];
        }
        if (entry is Commitment) {
          final first = dateKey(entry.start.toLocal());
          final last = dateKey(
            entry.end.subtract(const Duration(microseconds: 1)).toLocal(),
          );
          if (input.due.compareTo(first) >= 0 &&
              input.due.compareTo(last) <= 0) {
            return ['A commitment “${entry.title}” falls on the due date.'];
          }
        }
        return [];
      }).toList(),
      _ => [],
    };
  }

  Future<int> save(Record input, {bool confirmed = false}) => _run(() async {
    final user = _owner();
    final entry = _validate(input);
    final now = clock();
    final id = await store.mutate(user.id, (writer) async {
      final before = await writer.records();
      final existing = before
          .where((item) => item.id == entry.id && item.kind == entry.kind)
          .firstOrNull;
      if (entry.id != 0 && existing == null) {
        throw const RuleException('Record is unavailable.');
      }
      final conflicts = _conflicts(entry, before);
      if (conflicts.isNotEmpty && !confirmed) throw ConflictWarning(conflicts);
      final id = await writer.save(entry);
      if (entry is Goal &&
          (existing is! Goal ||
              existing.progress != entry.progress ||
              existing.status != entry.status)) {
        await writer.logProgress(id, entry, now);
      }
      if (entry is Event &&
          (entry.reminderAt != null ||
              (existing is Event && existing.reminderAt != null))) {
        await writer.queueReminder(id, entry.reminderAt);
      }
      if (entry is Budget || entry is Expense) {
        await _budgetAlerts(writer, before, await writer.records(), now);
      }
      return id;
    });
    if (entry is Event) await _syncReminders(user.id, askPermission: true);
    _workspace = await store.snapshot(user.id);
    return id;
  });

  Future<void> remove(Record entry) => _run(() async {
    final user = _owner();
    await store.mutate(user.id, (writer) async {
      final before = await writer.records();
      await writer.remove(entry);
      if (entry is Event) await writer.queueReminder(entry.id, null);
      if (entry is Expense) {
        await _budgetAlerts(writer, before, await writer.records(), clock());
      }
    });
    if (entry is Event) await _syncReminders(user.id);
    _workspace = await store.snapshot(user.id);
  });

  Future<void> _budgetAlerts(
    OwnerWrite writer,
    List<Record> before,
    List<Record> after,
    DateTime now,
  ) async {
    final old = Workspace(before, [], [], {});
    final next = Workspace(after, [], [], {});
    final priorBudgets = {
      for (final budget in old.of<Budget>()) budget.id: budget,
    };
    for (final budget in next.of<Budget>()) {
      final previous = priorBudgets[budget.id];
      final previousSpending = previous == null ? 0 : old.spent(previous);
      final total = next.spent(budget);
      if (budget.reached(total) &&
          (previous == null || !previous.reached(previousSpending))) {
        await writer.logAlert(budget, AlertKind.threshold, now);
      }
      if (total > budget.amount &&
          (previous == null || previousSpending <= previous.amount)) {
        await writer.logAlert(budget, AlertKind.exceeded, now);
      }
    }
  }

  Future<void> _syncReminders(
    int owner, {
    bool askPermission = false,
    bool retry = false,
  }) async {
    for (final job in await store.jobs(owner, retry: retry)) {
      ReminderState result;
      try {
        result = await reminders.apply(job, askPermission: askPermission);
      } on Exception {
        result = ReminderState.failed;
      }
      await store.finishJob(owner, job, result);
    }
  }

  Future<void> retryReminders() => _run(() async {
    final owner = _owner().id;
    await _syncReminders(owner, askPermission: true, retry: true);
    _workspace = await store.snapshot(owner);
  });
}
