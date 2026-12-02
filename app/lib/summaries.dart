import 'package:material_ui/material_ui.dart';

import 'editor.dart' show pickDay, selectField, stamp;
import 'model.dart';

class SummaryView extends StatefulWidget {
  const SummaryView({super.key, required this.data, required this.goals});
  final Workspace data;
  final bool goals;
  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  DateTime to = DateTime.now();
  late DateTime from = DateTime(to.year, to.month);
  String filter = 'all';

  Future<void> change(bool start) async {
    final date = await pickDay(context, start ? from : to);
    if (date != null && mounted) {
      setState(() {
        if (start) {
          from = date;
        } else {
          to = date;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = dateKey(from);
    final finish = dateKey(to);
    final valid = start.compareTo(finish) <= 0;
    final goals = widget.goals;
    final data = widget.data;
    final history = !valid || !goals
        ? <ProgressEntry>[]
        : data.goalHistory(
            start,
            finish,
            filter == 'all' ? null : GoalStatus.values.byName(filter),
          );
    final expenses = !valid || goals
        ? <Expense>[]
        : data.expenses(
            start,
            finish,
            filter == 'all' ? null : Category.values.byName(filter),
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(goals ? 'Progress history' : 'Financial summary'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => change(true),
                child: Text('From $start'),
              ),
              OutlinedButton(
                onPressed: () => change(false),
                child: Text('To $finish'),
              ),
            ],
          ),
          selectField<String>(
            goals ? 'Status at the time' : 'Category',
            filter,
            {
              'all': 'All',
              for (final value in goals ? GoalStatus.values : Category.values)
                value.name: humanize(value),
            },
            (value) => setState(() => filter = value),
          ),
          if (!valid)
            const ListTile(
              title: Text('Start date must be on or before end date.'),
            )
          else if (goals) ...[
            if (history.isEmpty)
              const ListTile(
                title: Text('No progress entries match these filters.'),
              ),
            for (final item in history)
              ListTile(
                title: Text(item.goalTitle),
                subtitle: Text(
                  '${stamp(context, item.at)} · ${humanize(item.status)}',
                ),
                trailing: Text('${item.percent}%'),
              ),
          ] else ...[
            ListTile(
              title: Text(
                'Total: ${money(expenses.fold<int>(0, (sum, item) => sum + item.amount))}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            if (expenses.isEmpty)
              const ListTile(title: Text('No expenses match these filters.')),
            for (final item in expenses)
              ListTile(
                title: Text(item.title),
                subtitle: Text(
                  item.note.isEmpty ? item.date : '${item.date} · ${item.note}',
                ),
                trailing: Text(money(item.amount)),
              ),
          ],
        ],
      ),
    );
  }
}
