import 'package:sqflite/sqflite.dart';

import 'sale.dart';

/// What the phone keeps so it can sell without the server.
class LocalStore {
  LocalStore._(this._db);

  final Database _db;

  static Future<LocalStore> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
          await db.execute('''
            CREATE TABLE sales (
              client_id TEXT PRIMARY KEY,
              account TEXT NOT NULL,
              payload TEXT NOT NULL,
              taken TEXT NOT NULL,
              receipt TEXT NOT NULL,
              sold_at INTEGER NOT NULL,
              status TEXT NOT NULL,
              error TEXT,
              synced_at INTEGER
            )''');
          await db.execute(
            'CREATE INDEX sales_account ON sales (account, sold_at)',
          );
        },
      ),
    );

    // The app closed halfway through sending: the server may or may not have it, so ask again.
    await db.update(
      'sales',
      {'status': SaleStatus.pending.name},
      where: 'status = ?',
      whereArgs: [SaleStatus.sending.name],
    );

    return LocalStore._(db);
  }

  Future<String?> read(String key) async {
    final rows = await _db.query('meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  Future<void> write(String key, String value) => _db.insert('meta', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> forget(String key) =>
      _db.delete('meta', where: 'key = ?', whereArgs: [key]);

  /// Recent sales and every sale the server doesn't have yet, newest first.
  Future<List<StoredSale>> sales(String account) async {
    final since = DateTime.now().subtract(const Duration(days: 30));
    final rows = await _db.query(
      'sales',
      where: 'account = ? AND (sold_at >= ? OR status != ?)',
      whereArgs: [
        account,
        since.millisecondsSinceEpoch,
        SaleStatus.synced.name,
      ],
      orderBy: 'sold_at DESC',
    );
    return rows.map(StoredSale.fromRow).toList();
  }

  Future<void> save(StoredSale sale) => _db.insert(
    'sales',
    sale.toRow(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<void> delete(String clientId) =>
      _db.delete('sales', where: 'client_id = ?', whereArgs: [clientId]);

  Future<void> close() => _db.close();
}
