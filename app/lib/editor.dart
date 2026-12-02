import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'model.dart';

export 'accounts.dart';
export 'summaries.dart';

String stamp(BuildContext context, DateTime time) {
  final local = time.toLocal();
  final format = MaterialLocalizations.of(context);
  return '${format.formatMediumDate(local)} · ${format.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

String failure(Object error) => error is RuleException
    ? error.message
    : 'Could not complete that action. Please try again.';

Future<DateTime?> pickDay(BuildContext context, DateTime date) =>
    showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );

Widget selectField<T>(
  String label,
  T value,
  Map<T, String> items,
  ValueChanged<T>? change,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: DropdownButtonFormField<T>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    isExpanded: true,
    items: [
      for (final item in items.entries)
        DropdownMenuItem(value: item.key, child: Text(item.value)),
    ],
    onChanged: change == null
        ? null
        : (next) {
            if (next != null) change(next);
          },
  ),
);

class RecordEditor extends StatefulWidget {
  const RecordEditor({
    super.key,
    required this.controller,
    required this.kind,
    this.existing,
  });
  final WorkspaceController controller;
  final Kind kind;
  final Record? existing;
  @override
  State<RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends State<RecordEditor> {
  final title = TextEditingController();
  final note = TextEditingController();
  final amount = TextEditingController();
  final threshold = TextEditingController(text: '80');
  final reminder = TextEditingController();
  late DateTime start;
  late DateTime end;
  Priority priority = Priority.medium;
  TaskStatus task = TaskStatus.notStarted;
  GoalStatus goal = GoalStatus.active;
  Category? category;
  int progress = 0;
  bool busy = false;
  String? error;
  Kind get kind => widget.kind;

  @override
  void initState() {
    super.initState();
    final now = widget.controller.clock().toLocal();
    start = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 30));
    end = start.add(const Duration(hours: 1));
    if (kind == Kind.budget) {
      start = DateTime(now.year, now.month);
      end = DateTime(now.year, now.month + 1, 0);
    }
    if (kind == Kind.expense) category = Category.other;
    final item = widget.existing;
    if (item == null) return;
    title.text = item.title;
    if (item is Commitment) {
      start = item.start.toLocal();
      end = item.end.toLocal();
      note.text = item.note;
      if (item is Event && item.reminderMinutes != null) {
        reminder.text = item.reminderMinutes.toString();
      }
    } else if (item is Task) {
      start = DateTime.parse(item.due);
      task = item.status;
      priority = item.priority;
    } else if (item is Goal) {
      progress = item.progress;
      goal = item.status == GoalStatus.paused ? item.status : GoalStatus.active;
    } else if (item is Budget) {
      start = DateTime.parse(item.from);
      end = DateTime.parse(item.to);
      amount.text = (item.amount / 100).toStringAsFixed(2);
      threshold.text = item.threshold.toString();
      category = item.category;
    } else if (item is Expense) {
      start = DateTime.parse(item.date);
      amount.text = (item.amount / 100).toStringAsFixed(2);
      category = item.category;
      note.text = item.note;
    }
  }

  @override
  void dispose() {
    for (final field in [title, note, amount, threshold, reminder]) {
      field.dispose();
    }
    super.dispose();
  }

  int number(String value, String field) =>
      int.tryParse(value.trim()) ??
      (throw RuleException('Enter a whole number for $field.'));
  Record input() {
    final id = widget.existing?.id ?? 0;
    final name = title.text.trim();
    final description = note.text.trim();
    return switch (kind) {
      Kind.appointment => Appointment(id, name, start, end, description),
      Kind.event => Event(
        id,
        name,
        start,
        end,
        description,
        reminder.text.trim().isEmpty ? null : number(reminder.text, 'reminder'),
      ),
      Kind.task => Task(id, name, dateKey(start), priority, task),
      Kind.goal => Goal(id, name, progress, goal),
      Kind.budget => Budget(
        id,
        name,
        dateKey(start),
        dateKey(end),
        parseMoney(amount.text),
        number(threshold.text, 'threshold'),
        category,
      ),
      Kind.expense => Expense(
        id,
        dateKey(start),
        parseMoney(amount.text),
        category!,
        description,
      ),
    };
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final entry = input();
      try {
        await widget.controller.save(entry);
      } on ConflictWarning catch (warning) {
        if (!mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('Potential schedule conflict'),
            content: Text(warning.messages.join('\n\n')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Back to edit'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save anyway'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        await widget.controller.save(entry, confirmed: true);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (exception) {
      if (mounted) setState(() => error = failure(exception));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changeDate(bool first, bool timed) async {
    final original = first ? start : end;
    final day = await pickDay(context, original);
    if (day == null || !mounted) return;
    var value = day;
    if (timed) {
      final choice = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(original),
      );
      if (!mounted || choice == null) return;
      value = DateTime(
        day.year,
        day.month,
        day.day,
        choice.hour,
        choice.minute,
      );
    }
    setState(() {
      if (first) {
        start = value;
      } else {
        end = value;
      }
    });
  }

  Widget date(String label, {bool first = true, bool timed = false}) {
    final value = first ? start : end;
    return OutlinedButton.icon(
      onPressed: busy ? null : () => changeDate(first, timed),
      icon: const Icon(Icons.calendar_today_outlined),
      label: Text('$label: ${timed ? stamp(context, value) : dateKey(value)}'),
    );
  }

  Widget field(
    TextEditingController control,
    String label, {
    bool numeric = false,
    bool decimal = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: control,
      enabled: !busy,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
      keyboardType: numeric
          ? TextInputType.numberWithOptions(decimal: decimal)
          : null,
    ),
  );

  Widget enumField<T extends Enum>(
    String label,
    T value,
    List<T> values,
    ValueChanged<T> change,
  ) => selectField<T>(label, value, {
    for (final item in values) item: humanize(item),
  }, busy ? null : change);

  @override
  Widget build(BuildContext context) {
    final timed = kind == Kind.appointment || kind == Kind.event;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.existing == null ? 'Add' : 'Edit'} ${kind.label.toLowerCase()}',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (kind != Kind.expense) field(title, 'Title'),
              if (timed) ...[
                date('Starts', timed: true),
                date('Ends', first: false, timed: true),
                field(note, 'Details (optional)', lines: 3),
              ],
              if (kind == Kind.event)
                field(
                  reminder,
                  'Remind me (minutes before, optional)',
                  numeric: true,
                ),
              if (kind == Kind.task) ...[
                date('Due date'),
                enumField(
                  'Priority',
                  priority,
                  Priority.values,
                  (value) => setState(() => priority = value),
                ),
                enumField(
                  'Status',
                  task,
                  TaskStatus.values,
                  (value) => setState(() => task = value),
                ),
              ],
              if (kind == Kind.goal) ...[
                Text('Progress: $progress%'),
                Slider(
                  value: progress.toDouble(),
                  max: 100,
                  divisions: 100,
                  label: '$progress%',
                  semanticFormatterCallback: (value) =>
                      '${value.round()} percent',
                  onChanged: busy
                      ? null
                      : (value) => setState(() => progress = value.round()),
                ),
                if (progress == 100)
                  const Text('Status: Completed')
                else
                  enumField('Status', goal, [
                    GoalStatus.active,
                    GoalStatus.paused,
                  ], (value) => setState(() => goal = value)),
              ],
              if (kind == Kind.budget || kind == Kind.expense) ...[
                field(amount, 'Amount (EGP)', numeric: true, decimal: true),
                if (kind == Kind.budget) ...[
                  date('Period starts'),
                  date('Period ends', first: false),
                  field(threshold, 'Alert threshold (%)', numeric: true),
                ] else
                  date('Expense date'),
                selectField<String>(
                  'Category',
                  category?.name ?? 'all',
                  {
                    if (kind == Kind.budget) 'all': 'All categories',
                    for (final option in Category.values)
                      option.name: humanize(option),
                  },
                  busy
                      ? null
                      : (value) => setState(
                          () => category = value == 'all'
                              ? null
                              : Category.values.byName(value),
                        ),
                ),
                if (kind == Kind.expense)
                  field(note, 'Description (optional)', lines: 3),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(
                  busy ? 'Saving…' : 'Save ${kind.label.toLowerCase()}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
