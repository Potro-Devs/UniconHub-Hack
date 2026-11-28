import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Android stores the entire mutation and its outbox atomically in SQLite.
/// Browser previews use local storage; neither adapter requires the network.
class LocalDatabase {
  Database? _db;
  Future<Map<String, dynamic>?> read() async {
    String? raw;
    if (kIsWeb) {
      raw = (await SharedPreferences.getInstance()).getString('axi.mobile.v1');
    } else {
      _db ??= await openDatabase(
        '${await getDatabasesPath()}/axi_mobile.db',
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          await db.rawQuery('PRAGMA journal_mode = WAL');
          await db.execute('PRAGMA busy_timeout = 5000');
        },
        onCreate: (db, _) => db.execute(
          'CREATE TABLE local_state (id INTEGER PRIMARY KEY, payload TEXT NOT NULL)',
        ),
      );
      final rows = await _db!.query(
        'local_state',
        where: 'id = ?',
        whereArgs: [1],
      );
      if (rows.isNotEmpty) raw = rows.first['payload'] as String;
    }
    return raw == null ? null : Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<void> write(Map<String, dynamic> value) async {
    final raw = jsonEncode(value);
    if (kIsWeb) {
      final saved = await (await SharedPreferences.getInstance()).setString(
        'axi.mobile.v1',
        raw,
      );
      if (!saved) throw StateError('No se pudo guardar en este dispositivo.');
    } else {
      if (_db == null) await read();
      await _db!.transaction(
        (txn) => txn.insert('local_state', {
          'id': 1,
          'payload': raw,
        }, conflictAlgorithm: ConflictAlgorithm.replace),
      );
    }
  }
}
