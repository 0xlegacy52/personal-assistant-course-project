import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'editor.dart';
import 'model.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.controller});
  final WorkspaceController controller;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  static const labels = ['Overview', 'Planner', 'Goals', 'Money', 'Account'];
  static const icons = [
    Icons.dashboard_outlined,
    Icons.calendar_month_outlined,
    Icons.flag_outlined,
    Icons.account_balance_wallet_outlined,
    Icons.person_outline,
  ];
  int tab = 0;
  Kind planner = Kind.appointment;
  Kind finance = Kind.budget;
  WorkspaceController get c => widget.controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final user = c.account;
      if (user == null) return AuthView(controller: c);
      final wide = MediaQuery.sizeOf(context).width >= 840;
      return Scaffold(
        appBar: AppBar(
          title: Text(labels[tab]),
          actions: [
            if (tab == 0)
              IconButton(
                tooltip: 'Budget alerts',
                icon: Badge(
                  isLabelVisible: c.workspace.alerts.isNotEmpty,
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: _alerts,
              ),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: _select,
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationDestination(
                      icon: Icon(icons[i]),
                      label: labels[i],
                    ),
                ],
              ),
        body: Row(
          children: [
            if (wide)
              NavigationRail(
                selectedIndex: tab,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: _select,
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationRailDestination(
                      icon: Icon(icons[i]),
                      label: Text(labels[i]),
                    ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  if (c.busy)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Saving or loading',
                    ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: switch (tab) {
                          0 => _overview(user),
                          1 => _records(
                            [Kind.appointment, Kind.task, Kind.event],
                            planner,
                            (value) => setState(() => planner = value),
                          ),
                          2 => _records(
                            [Kind.goal],
                            Kind.goal,
                            (_) {},
                            summary: true,
                          ),
                          3 => _records(
                            [Kind.budget, Kind.expense],
                            finance,
                            (value) => setState(() => finance = value),
                            summary: true,
                          ),
                          _ => _profile(user),
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  void _select(int value) => setState(() => tab = value);

  Widget _overview(Account user) {
    final data = c.workspace;
    final now = c.clock().toLocal();
    final end = DateTime(now.year, now.month, now.day + 7);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xff103c37),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'YOUR WORKSPACE',
                style: TextStyle(color: Color(0xffc5efdf), letterSpacing: 1.4),
              ),
              const SizedBox(height: 10),
              Text(
                'Hello, ${user.name}',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                MaterialLocalizations.of(context).formatFullDate(now),
                style: const TextStyle(color: Color(0xffc5efdf)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: c.busy ? null : () => _edit(Kind.task),
              icon: const Icon(Icons.add),
              label: const Text('New task'),
            ),
            OutlinedButton.icon(
              onPressed: c.busy ? null : () => _edit(Kind.expense),
              icon: const Icon(Icons.add),
              label: const Text('Log expense'),
            ),
          ],
        ),
        _group(
          'Schedule · next 7 days',
          data
              .of<Commitment>()
              .where(
                (entry) => entry.end.isAfter(now) && entry.start.isBefore(end),
              )
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start)),
        ),
        _group(
          'Pending tasks',
          data.of<Task>().where((entry) => entry.pending).toList()
            ..sort((a, b) => a.due.compareTo(b.due)),
        ),
        _group(
          'Active goals',
          data.of<Goal>().where((entry) => entry.status == GoalStatus.active),
        ),
        _group(
          'Current budgets',
          data.of<Budget>().where((entry) => entry.covers(dateKey(now))),
        ),
      ],
    );
  }

  Widget _group(String label, Iterable<Record> items) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleLarge),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Nothing to show yet.'),
          ),
        for (final entry in items) _tile(entry),
      ],
    ),
  );

  Widget _records(
    List<Kind> options,
    Kind kind,
    ValueChanged<Kind> select, {
    bool summary = false,
  }) {
    final items =
        c.workspace.records.where((entry) => entry.kind == kind).toList()..sort(
          (a, b) => switch ((a, b)) {
            (Commitment a, Commitment b) => a.start.compareTo(b.start),
            (Task a, Task b) => a.due.compareTo(b.due),
            (Expense a, Expense b) => b.date.compareTo(a.date),
            _ => b.id.compareTo(a.id),
          },
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (options.length > 1)
                for (final option in options)
                  ChoiceChip(
                    label: Text(option.plural),
                    selected: option == kind,
                    onSelected: (_) => select(option),
                  ),
              if (summary)
                ActionChip(
                  avatar: const Icon(Icons.bar_chart, size: 18),
                  label: Text(
                    kind == Kind.goal
                        ? 'Progress history'
                        : 'Financial summary',
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SummaryView(
                        data: c.workspace,
                        goals: kind == Kind.goal,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: c.busy ? null : () => _edit(kind),
              icon: const Icon(Icons.add),
              label: Text('Add ${kind.label.toLowerCase()}'),
            ),
          ),
        ),
        if (kind == Kind.event)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: c.busy ? null : () => _action(c.retryReminders),
                child: const Text('Retry reminders'),
              ),
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? Center(child: Text('No ${kind.plural.toLowerCase()} yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _tile(items[i]),
                ),
        ),
      ],
    );
  }

  String _details(Record item) {
    String note(String value) => value.isEmpty ? '' : '\n$value';
    String dates(Commitment item) =>
        '${stamp(context, item.start)} → ${stamp(context, item.end)}${note(item.note)}';
    if (item is Budget) {
      final spent = c.workspace.spent(item);
      return '${item.from} → ${item.to} · ${item.category == null ? 'All categories' : humanize(item.category!)}\n'
          '${money(spent)} spent · ${money(item.amount - spent)} remaining · alert at ${item.threshold}%';
    }
    return switch (item) {
      Appointment() => dates(item),
      Event() =>
        '${dates(item)}${item.reminderMinutes == null ? '' : '\nReminder: ${humanize(c.workspace.reminders[item.id] ?? ReminderState.pending)}'}',
      Task() =>
        '${item.due} · ${humanize(item.priority)} priority · ${humanize(item.status)}${item.pending && item.due.compareTo(dateKey(c.clock().toLocal())) < 0 ? ' · Overdue' : ''}',
      Goal() => '${item.progress}% · ${humanize(item.status)}',
      Expense() => '${money(item.amount)} · ${item.date}${note(item.note)}',
      Budget() => '',
    };
  }

  Widget _tile(Record item) => Card(
    elevation: 0,
    margin: const EdgeInsets.symmetric(vertical: 4),
    child: ListTile(
      title: Text(
        item.title,
        textDirection: RegExp(r'^[\u0600-\u06ff]').hasMatch(item.title)
            ? TextDirection.rtl
            : null,
      ),
      subtitle: Text(_details(item)),
      onTap: c.busy ? null : () => _edit(item.kind, current: item),
      trailing: PopupMenuButton<String>(
        tooltip: 'Actions for ${item.title}',
        enabled: !c.busy,
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
        onSelected: (value) {
          if (value == 'edit') {
            _edit(item.kind, current: item);
          } else {
            _delete(item);
          }
        },
      ),
    ),
  );

  Future<void> _edit(Kind kind, {Record? current}) async {
    final last = c.workspace.alerts.firstOrNull?.id;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RecordEditor(controller: c, kind: kind, existing: current),
      ),
    );
    if (saved != true || !mounted) return;
    final alerts = c.workspace.alerts.takeWhile((alert) => alert.id != last);
    String message = 'Saved.';
    if (alerts.isNotEmpty) {
      message = alerts
          .map((item) => '${item.budgetTitle}: ${_alertText(item.kind)}')
          .join('\n');
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete(Record item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${item.kind.label.toLowerCase()}?'),
        content: Text(
          item is Goal
              ? 'The goal and its progress history will be removed.'
              : '“${item.title}” will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _action(() => c.remove(item));
  }

  String _alertText(AlertKind kind) =>
      kind == AlertKind.threshold ? 'Threshold reached' : 'Budget exceeded';

  void _alerts() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Budget alerts', style: Theme.of(context).textTheme.titleLarge),
          if (c.workspace.alerts.isEmpty)
            const ListTile(title: Text('No budget alerts yet.')),
          for (final alert in c.workspace.alerts)
            ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: Text(alert.budgetTitle),
              subtitle: Text(
                '${_alertText(alert.kind)} · ${stamp(context, alert.at)}',
              ),
            ),
        ],
      ),
    ),
  );

  Widget _profile(Account user) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(user.name, style: Theme.of(context).textTheme.headlineSmall),
      Text(user.email),
      const SizedBox(height: 12),
      ListTile(
        leading: const Icon(Icons.edit_outlined),
        title: const Text('Edit display name'),
        onTap: c.busy ? null : () => _profileDialog(user, false),
      ),
      ListTile(
        leading: const Icon(Icons.lock_outline),
        title: const Text('Change password'),
        onTap: c.busy ? null : () => _profileDialog(user, true),
      ),
      ListTile(
        leading: const Icon(Icons.logout),
        title: const Text('Sign out'),
        onTap: c.busy
            ? null
            : () {
                _select(0);
                c.signOut();
              },
      ),
    ],
  );

  void _profileDialog(Account user, bool password) => showDialog<void>(
    context: context,
    builder: (_) =>
        AccountEditor(controller: c, user: user, password: password),
  );

  Future<void> _action(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure(error))));
      }
    }
  }
}
