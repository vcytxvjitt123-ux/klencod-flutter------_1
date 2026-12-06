import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class IssuerCode {
  final int? id;
  final String code;
  final String codeHash;
  final String buyerName;
  final String buyerPhone;
  final int amount;
  final String status;
  final String createdAt;
  final String? paymentConfirmedAt;
  final String? notes;
  IssuerCode({this.id, required this.code, required this.codeHash, this.buyerName = '', this.buyerPhone = '', this.amount = 200, this.status = 'unused', required this.createdAt, this.paymentConfirmedAt, this.notes});
  Map<String, dynamic> toMap() => {'id': id, 'code': code, 'codeHash': codeHash, 'buyerName': buyerName, 'buyerPhone': buyerPhone, 'amount': amount, 'status': status, 'createdAt': createdAt, 'paymentConfirmedAt': paymentConfirmedAt, 'notes': notes};
  factory IssuerCode.fromMap(Map<String, dynamic> m) => IssuerCode(id: m['id'] as int?, code: m['code'] as String, codeHash: m['codeHash'] as String, buyerName: (m['buyerName'] as String?) ?? '', buyerPhone: (m['buyerPhone'] as String?) ?? '', amount: m['amount'] as int, status: m['status'] as String, createdAt: m['createdAt'] as String, paymentConfirmedAt: m['paymentConfirmedAt'] as String?, notes: m['notes'] as String?);
  IssuerCode copyWith({String? status}) => IssuerCode(id: id, code: code, codeHash: codeHash, buyerName: buyerName, buyerPhone: buyerPhone, amount: amount, status: status ?? this.status, createdAt: createdAt, paymentConfirmedAt: paymentConfirmedAt, notes: notes);
}

class IssuerDb {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(p.join(dir, 'miyar_issuer.db'), version: 1, onCreate: (db, v) async {
      await db.execute('CREATE TABLE codes(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT UNIQUE, codeHash TEXT, buyerName TEXT, buyerPhone TEXT, amount INTEGER, status TEXT, createdAt TEXT, paymentConfirmedAt TEXT, notes TEXT)');
      await db.execute('CREATE TABLE audit(id INTEGER PRIMARY KEY AUTOINCREMENT, codeId INTEGER, action TEXT, at TEXT, detail TEXT)');
    });
    return _db!;
  }

  static Future<int> insertCode(IssuerCode c, String auditDetail) async {
    final d = await db;
    return d.transaction((txn) async {
      final id = await txn.insert('codes', c.toMap()..remove('id'));
      await txn.insert('audit', {'codeId': id, 'action': 'ISSUED', 'at': DateTime.now().toIso8601String(), 'detail': auditDetail});
      return id;
    });
  }

  static Future<List<IssuerCode>> listCodes({String? query}) async {
    final d = await db;
    if (query == null || query.trim().isEmpty) {
      final rows = await d.query('codes', orderBy: 'id DESC');
      return rows.map(IssuerCode.fromMap).toList();
    }
    final q = '%${query.trim()}%';
    final rows = await d.query('codes', where: 'code LIKE ? OR buyerName LIKE ? OR buyerPhone LIKE ?', whereArgs: [q, q, q], orderBy: 'id DESC');
    return rows.map(IssuerCode.fromMap).toList();
  }

  static Future<void> updateStatus(IssuerCode c, String newStatus, String auditDetail) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.update('codes', {'status': newStatus}, where: 'id=?', whereArgs: [c.id]);
      await txn.insert('audit', {'codeId': c.id, 'action': newStatus, 'at': DateTime.now().toIso8601String(), 'detail': auditDetail});
    });
  }

  static Future<List<Map<String, dynamic>>> auditLog() async {
    final d = await db;
    return d.query('audit', orderBy: 'id DESC', limit: 200);
  }
}