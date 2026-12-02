enum Kind {
  appointment('Appointment', 'Appointments'),
  task('Task', 'Tasks'),
  goal('Goal', 'Goals'),
  event('Event', 'Events'),
  budget('Budget', 'Budgets'),
  expense('Expense', 'Expenses');

  const Kind(this.label, this.plural);
  final String label;
  final String plural;
}

enum Priority { low, medium, high }

enum TaskStatus { notStarted, inProgress, completed }

enum GoalStatus { active, paused, completed }

enum Category {
  food,
  transport,
  education,
  housing,
  health,
  entertainment,
  other,
}

enum AlertKind { threshold, exceeded }

enum ReminderState { pending, scheduled, permissionRequired, expired, failed }

String humanize(Enum value) {
  final text = value.name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => ' ${m[0]!.toLowerCase()}',
  );
  return '${text[0].toUpperCase()}${text.substring(1)}';
}

class RuleException implements Exception {
  const RuleException(this.message);
  final String message;
  @override
  String toString() => message;
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String money(int cents) {
  final absolute = cents.abs();
  return '${cents < 0 ? '−' : ''}EGP ${absolute ~/ 100}.${(absolute % 100).toString().padLeft(2, '0')}';
}

int parseMoney(String raw) {
  final parts = RegExp(r'^([0-9]{1,9})(?:\.([0-9]{1,2}))?$')
      .firstMatch(raw.trim());
  if (parts == null) {
    throw const RuleException(
      'Enter a positive amount with up to two decimal places.',
    );
  }
  final cents =
      int.parse(parts[1]!) * 100 + int.parse((parts[2] ?? '').padRight(2, '0'));
  if (cents <= 0) {
    throw const RuleException('Amount must be greater than zero.');
  }
  return cents;
}

class Account {
  const Account(this.id, this.email, this.name);
  final int id;
  final String email;
  final String name;
}

sealed class Record {
  const Record(this.id);
  final int id;
  Kind get kind;
  String get title;
  Map<String, Object?> toMap();

  static Record decode(int id, Kind kind, Map<String, dynamic> m) {
    String text(String key) => m[key] as String? ?? '';
    int number(String key) => m[key] as int;
    DateTime instant(String key) => DateTime.parse(text(key)).toUtc();
    return switch (kind) {
      Kind.appointment => Appointment(
        id,
        text('title'),
        instant('start'),
        instant('end'),
        text('note'),
      ),
      Kind.event => Event(
        id,
        text('title'),
        instant('start'),
        instant('end'),
        text('note'),
        m['reminder'] as int?,
      ),
      Kind.task => Task(
        id,
        text('title'),
        text('due'),
        Priority.values.byName(text('priority')),
        TaskStatus.values.byName(text('status')),
      ),
      Kind.goal => Goal(
        id,
        text('title'),
        number('progress'),
        GoalStatus.values.byName(text('status')),
      ),
      Kind.budget => Budget(
        id,
        text('title'),
        text('from'),
        text('to'),
        number('amount'),
        number('threshold'),
        m['category'] == null ? null : Category.values.byName(text('category')),
      ),
      Kind.expense => Expense(
        id,
        text('date'),
        number('amount'),
        Category.values.byName(text('category')),
        text('note'),
      ),
    };
  }
}

sealed class Commitment extends Record {
  const Commitment(super.id, this.title, this.start, this.end, this.note);
  @override
  final String title;
  final DateTime start;
  final DateTime end;
  final String note;
  bool overlaps(Commitment other) =>
      start.isBefore(other.end) && other.start.isBefore(end);
  @override
  Map<String, Object?> toMap() => {
    'title': title,
    'start': start.toUtc().toIso8601String(),
    'end': end.toUtc().toIso8601String(),
    'note': note,
  };
}

final class Appointment extends Commitment {
  const Appointment(super.id, super.title, super.start, super.end, super.note);
  @override
  Kind get kind => Kind.appointment;
}

final class Event extends Commitment {
  const Event(
    super.id,
    super.title,
    super.start,
    super.end,
    super.note,
    this.reminderMinutes,
  );
  final int? reminderMinutes;
  DateTime? get reminderAt => reminderMinutes == null
      ? null
      : start.subtract(Duration(minutes: reminderMinutes!));
  @override
  Kind get kind => Kind.event;
  @override
  Map<String, Object?> toMap() => {
    ...super.toMap(),
    'reminder': reminderMinutes,
  };
}

final class Task extends Record {
  const Task(super.id, this.title, this.due, this.priority, this.status);
  @override
  final String title;
  final String due;
  final Priority priority;
  final TaskStatus status;
  bool get pending => status != TaskStatus.completed;
  @override
  Kind get kind => Kind.task;
  @override
  Map<String, Object?> toMap() => {
    'title': title,
    'due': due,
    'priority': priority.name,
    'status': status.name,
  };
}

final class Goal extends Record {
  const Goal(super.id, this.title, this.progress, this.status);
  @override
  final String title;
  final int progress;
  final GoalStatus status;
  @override
  Kind get kind => Kind.goal;
  @override
  Map<String, Object?> toMap() => {
    'title': title,
    'progress': progress,
    'status': status.name,
  };
}

final class Budget extends Record {
  const Budget(
    super.id,
    this.title,
    this.from,
    this.to,
    this.amount,
    this.threshold,
    this.category,
  );
  @override
  final String title;
  final String from;
  final String to;
  final int amount;
  final int threshold;
  final Category? category;
  bool covers(String day) => day.compareTo(from) >= 0 && day.compareTo(to) <= 0;
  bool matches(Expense expense) =>
      covers(expense.date) &&
      (category == null || category == expense.category);
  bool reached(int spent) => spent * 100 >= amount * threshold;
  @override
  Kind get kind => Kind.budget;
  @override
  Map<String, Object?> toMap() => {
    'title': title,
    'from': from,
    'to': to,
    'amount': amount,
    'threshold': threshold,
    'category': category?.name,
  };
}

final class Expense extends Record {
  const Expense(super.id, this.date, this.amount, this.category, this.note);
  final String date;
  final int amount;
  final Category category;
  final String note;
  @override
  String get title => humanize(category);
  @override
  Kind get kind => Kind.expense;
  @override
  Map<String, Object?> toMap() => {
    'date': date,
    'amount': amount,
    'category': category.name,
    'note': note,
  };
}

class ProgressEntry {
  const ProgressEntry(
    this.goalId,
    this.goalTitle,
    this.at,
    this.percent,
    this.status,
  );
  final int goalId;
  final String goalTitle;
  final DateTime at;
  final int percent;
  final GoalStatus status;
}

class BudgetAlert {
  const BudgetAlert(this.id, this.budgetTitle, this.kind, this.at);
  final int id;
  final String budgetTitle;
  final AlertKind kind;
  final DateTime at;
}

class ReminderJob {
  const ReminderJob(this.eventId, this.at, this.state);
  final int eventId;
  final DateTime? at;
  final ReminderState state;
}

class Workspace {
  const Workspace(this.records, this.progress, this.alerts, this.reminders);
  static const empty = Workspace([], [], [], {});
  final List<Record> records;
  final List<ProgressEntry> progress;
  final List<BudgetAlert> alerts;
  final Map<int, ReminderState> reminders;

  List<T> of<T extends Record>() => records.whereType<T>().toList();
  int spent(Budget budget) => of<Expense>()
      .where(budget.matches)
      .fold(0, (sum, entry) => sum + entry.amount);
  List<Expense> expenses(String from, String to, Category? category) =>
      of<Expense>()
          .where(
            (entry) =>
                entry.date.compareTo(from) >= 0 &&
                entry.date.compareTo(to) <= 0 &&
                (category == null || entry.category == category),
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  List<ProgressEntry> goalHistory(String from, String to, GoalStatus? status) =>
      progress.where((entry) {
        final day = dateKey(entry.at.toLocal());
        return day.compareTo(from) >= 0 &&
            day.compareTo(to) <= 0 &&
            (status == null || entry.status == status);
      }).toList();
}

abstract interface class ReminderGateway {
  Future<ReminderState> apply(ReminderJob job, {required bool askPermission});
}

abstract interface class PasswordHasher {
  Future<String> hash(String password);
  Future<bool> matches(String password, String stored);
}
