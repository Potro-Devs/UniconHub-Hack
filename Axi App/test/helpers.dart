import 'dart:convert';

import 'package:axi_app/data/local_database.dart';

/// A process-independent storage adapter: reads and writes never share map references.
class MemoryDatabase extends LocalDatabase {
  String? payload;
  int writes = 0;
  @override
  Future<Map<String, dynamic>?> read() async =>
      payload == null ? null : Map<String, dynamic>.from(jsonDecode(payload!));
  @override
  Future<void> write(Map<String, dynamic> value) async {
    payload = jsonEncode(value);
    writes++;
  }
}
