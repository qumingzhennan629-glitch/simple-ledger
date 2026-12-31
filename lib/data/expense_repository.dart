import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/expense.dart';

abstract class ExpenseRepository {
  Future<List<Expense>> getExpensesInRange(
    DateTime start,
    DateTime endExclusive,
  );

  Future<Expense> addExpense(Expense expense);

  Future<void> updateExpense(Expense expense);

  Future<void> deleteExpense(int id);
}

class SqliteExpenseRepository implements ExpenseRepository {
  SqliteExpenseRepository({this.dbName = 'simple_ledger.db'});

  final String dbName;
  Database? _database;

  Future<Database> _getDb() async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }

    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, dbName);
    final db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE expenses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            amount_cents INTEGER NOT NULL,
            spent_at INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_expenses_spent_at ON expenses(spent_at)',
        );
      },
    );
    _database = db;
    return db;
  }

  @override
  Future<List<Expense>> getExpensesInRange(
    DateTime start,
    DateTime endExclusive,
  ) async {
    final db = await _getDb();
    final rows = await db.query(
      'expenses',
      where: 'spent_at >= ? AND spent_at < ?',
      whereArgs: [
        start.millisecondsSinceEpoch,
        endExclusive.millisecondsSinceEpoch,
      ],
      orderBy: 'spent_at DESC, id DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  @override
  Future<Expense> addExpense(Expense expense) async {
    final db = await _getDb();
    final id = await db.insert('expenses', expense.toMap());
    return expense.copyWith(id: id);
  }

  @override
  Future<void> updateExpense(Expense expense) async {
    final id = expense.id;
    if (id == null) {
      throw ArgumentError('Cannot update expense without an id.');
    }
    final db = await _getDb();
    await db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> deleteExpense(int id) async {
    final db = await _getDb();
    await db.delete(
      'expenses',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

class InMemoryExpenseRepository implements ExpenseRepository {
  InMemoryExpenseRepository([List<Expense>? initial])
      : _items = List<Expense>.from(initial ?? const []) {
    for (final item in _items) {
      if ((item.id ?? 0) >= _nextId) {
        _nextId = (item.id ?? 0) + 1;
      }
    }
  }

  final List<Expense> _items;
  int _nextId = 1;

  @override
  Future<List<Expense>> getExpensesInRange(
    DateTime start,
    DateTime endExclusive,
  ) async {
    final filtered = _items.where((e) {
      return !e.spentAt.isBefore(start) && e.spentAt.isBefore(endExclusive);
    }).toList();
    filtered.sort((a, b) {
      final cmp = b.spentAt.compareTo(a.spentAt);
      if (cmp != 0) return cmp;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return filtered;
  }

  @override
  Future<Expense> addExpense(Expense expense) async {
    final created = expense.copyWith(id: expense.id ?? _nextId++);
    _items.add(created);
    return created;
  }

  @override
  Future<void> updateExpense(Expense expense) async {
    final idx = _items.indexWhere((e) => e.id == expense.id);
    if (idx >= 0) {
      _items[idx] = expense;
    }
  }

  @override
  Future<void> deleteExpense(int id) async {
    _items.removeWhere((e) => e.id == id);
  }
}
