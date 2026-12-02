import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'model.dart';

class SqlStore {
  SqlStore(this.db);
  final Database db;

  static Future<SqlStore> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE accounts(id INTEGER PRIMARY KEY, email TEXT NOT NULL UNIQUE, name TEXT NOT NULL, credential TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE records(id INTEGER PRIMARY KEY AUTOINCREMENT, owner INTEGER NOT NULL REFERENCES accounts(id), kind TEXT NOT NULL, body TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE INDEX records_owner_kind ON records(owner, kind)',
          );
          await db.execute(
            'CREATE TABLE progress(id INTEGER PRIMARY KEY, owner INTEGER NOT NULL REFERENCES accounts(id), goal INTEGER NOT NULL, title TEXT NOT NULL, at TEXT NOT NULL, percent INTEGER NOT NULL, status TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE INDEX progress_owner ON progress(owner, id)',
          );
          await db.execute(
            'CREATE TABLE alerts(id INTEGER PRIMARY KEY, owner INTEGER NOT NULL REFERENCES accounts(id), title TEXT NOT NULL, at TEXT NOT NULL, kind TEXT NOT NULL)',
          );
          await db.execute('CREATE INDEX alerts_owner ON alerts(owner, id)');
          await db.execute(
            'CREATE TABLE reminders(event INTEGER PRIMARY KEY, owner INTEGER NOT NULL REFERENCES accounts(id), at TEXT, state TEXT NOT NULL)',
          );
          await db.execute('CREATE INDEX reminders_owner ON reminders(owner)');
        },
      ),
    );
    return SqlStore(db);
  }

  Future<void> close() => db.close();

  Future<Account> createAccount(
    String email,
    String name,
    String credential,
  ) async {
    try {
      final id = await db.insert('accounts', {
        'email': email,
        'name': name,
        'credential': credential,
      });
      return Account(id, email, name);
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const RuleException('An account already exists for this email.');
      }
      rethrow;
    }
  }

  Account _account(Map<String, Object?> row) =>
      Account(row['id'] as int, row['email'] as String, row['name'] as String);

  Future<({Account account, String credential})?> credentials(
    String email,
  ) async {
    final items = await db.query(
      'accounts',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );
    if (items.isEmpty) return null;
    return (
      account: _account(items.single),
      credential: items.single['credential'] as String,
    );
  }

  Future<Account> rename(Account user, String name) async {
    await db.update(
      'accounts',
      {'name': name},
      where: 'id = ?',
      whereArgs: [user.id],
    );
    return Account(user.id, user.email, name);
  }

  Future<void> replaceCredential(
    int owner,
    String expected,
    String credential,
  ) async {
    final changed = await db.update(
      'accounts',
      {'credential': credential},
      where: 'id = ? AND credential = ?',
      whereArgs: [owner, expected],
    );
    if (changed != 1) {
      throw const RuleException(
        'The password changed. Sign in again and retry.',
      );
    }
  }

  Record _record(Map<String, Object?> m) => Record.decode(
    m['id'] as int,
    Kind.values.byName(m['kind'] as String),
    jsonDecode(m['body'] as String) as Map<String, dynamic>,
  );

  Future<List<Record>> records(DatabaseExecutor executor, int owner) async =>
      (await executor.query(
        'records',
        where: 'owner = ?',
        whereArgs: [owner],
        orderBy: 'id',
      )).map(_record).toList();

  Future<Workspace> snapshot(int owner) => db.transaction((tx) async {
    final entries = await records(tx, owner);
    final progress = await tx.query(
      'progress',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'id DESC',
    );
    final alerts = await tx.query(
      'alerts',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'id DESC',
    );
    final jobs = await tx.query(
      'reminders',
      where: 'owner = ? AND at IS NOT NULL',
      whereArgs: [owner],
    );
    return Workspace(
      List.unmodifiable(entries),
      List.unmodifiable(
        progress.map(
          (r) => ProgressEntry(
            r['goal'] as int,
            r['title'] as String,
            DateTime.parse(r['at'] as String),
            r['percent'] as int,
            GoalStatus.values.byName(r['status'] as String),
          ),
        ),
      ),
      List.unmodifiable(
        alerts.map(
          (r) => BudgetAlert(
            r['id'] as int,
            r['title'] as String,
            AlertKind.values.byName(r['kind'] as String),
            DateTime.parse(r['at'] as String),
          ),
        ),
      ),
      Map.unmodifiable({
        for (final r in jobs)
          r['event'] as int: ReminderState.values.byName(r['state'] as String),
      }),
    );
  });

  Future<T> mutate<T>(
    int owner,
    Future<T> Function(OwnerWrite writer) action,
  ) => db.transaction((tx) => action(OwnerWrite(this, tx, owner)));

  Future<List<ReminderJob>> jobs(int owner, {required bool retry}) async {
    final rows = await db.query(
      'reminders',
      where: retry
          ? 'owner = ? AND state IN (?, ?, ?)'
          : 'owner = ? AND state = ?',
      whereArgs: [
        owner,
        ReminderState.pending.name,
        if (retry) ...[
          ReminderState.failed.name,
          ReminderState.permissionRequired.name,
        ],
      ],
    );
    return rows
        .map(
          (row) => ReminderJob(
            row['event'] as int,
            DateTime.tryParse(row['at'] as String? ?? ''),
            ReminderState.values.byName(row['state'] as String),
          ),
        )
        .toList();
  }

  Future<void> finishJob(
    int owner,
    ReminderJob job,
    ReminderState state,
  ) async {
    final at = job.at;
    final instantFilter = at == null ? 'at IS NULL' : 'at = ?';
    final where = 'event = ? AND owner = ? AND $instantFilter AND state = ?';
    final keys = [
      job.eventId,
      owner,
      if (at != null) at.toIso8601String(),
      job.state.name,
    ];
    if (job.at == null && state == ReminderState.scheduled) {
      await db.delete('reminders', where: where, whereArgs: keys);
    } else {
      await db.update(
        'reminders',
        {'state': state.name},
        where: where,
        whereArgs: keys,
      );
    }
  }
}

class OwnerWrite {
  OwnerWrite(this._store, this._tx, this._owner);
  final SqlStore _store;
  final Transaction _tx;
  final int _owner;

  Future<List<Record>> records() => _store.records(_tx, _owner);

  Future<int> save(Record record) async {
    final fields = {
      'owner': _owner,
      'kind': record.kind.name,
      'body': jsonEncode(record.toMap()),
    };
    if (record.id == 0) return _tx.insert('records', fields);
    final changed = await _tx.update(
      'records',
      fields,
      where: 'id = ? AND owner = ? AND kind = ?',
      whereArgs: [record.id, _owner, record.kind.name],
    );
    if (changed != 1) throw const RuleException('Record is unavailable.');
    return record.id;
  }

  Future<void> remove(Record record) async {
    final changed = await _tx.delete(
      'records',
      where: 'id = ? AND owner = ? AND kind = ?',
      whereArgs: [record.id, _owner, record.kind.name],
    );
    if (changed != 1) throw const RuleException('Record is unavailable.');
    if (record is Goal) {
      await _tx.delete(
        'progress',
        where: 'goal = ? AND owner = ?',
        whereArgs: [record.id, _owner],
      );
    }
  }

  Future<void> logProgress(int id, Goal goal, DateTime now) async {
    await _tx.insert('progress', {
      'owner': _owner,
      'goal': id,
      'title': goal.title,
      'at': now.toUtc().toIso8601String(),
      'percent': goal.progress,
      'status': goal.status.name,
    });
  }

  Future<void> logAlert(Budget budget, AlertKind kind, DateTime now) async {
    await _tx.insert('alerts', {
      'owner': _owner,
      'title': budget.title,
      'kind': kind.name,
      'at': now.toUtc().toIso8601String(),
    });
  }

  Future<void> queueReminder(int id, DateTime? at) async {
    await _tx.insert('reminders', {
      'event': id,
      'owner': _owner,
      'at': at?.toUtc().toIso8601String(),
      'state': ReminderState.pending.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
