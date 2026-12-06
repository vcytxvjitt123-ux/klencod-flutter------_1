import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core/activation.dart';
import 'data/db.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IssuerApp());
}

class IssuerApp extends StatelessWidget {
  const IssuerApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إصدار رموز مِعيار - المطور',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF101D35)), useMaterial3: true, fontFamily: 'DroidKufi'),
      home: const IssuerHome(),
    );
  }
}

class IssuerHome extends StatefulWidget {
  const IssuerHome({super.key});
  @override
  State<IssuerHome> createState() => _IssuerHomeState();
}

class _IssuerHomeState extends State<IssuerHome> with SingleTickerProviderStateMixin {
  late TabController _tab;
  List<IssuerCode> _codes = [];
  List<Map<String, dynamic>> _audit = [];
  String _query = '';
  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final codes = await IssuerDb.listCodes(query: _query);
    final audit = await IssuerDb.auditLog();
    setState(() {
      _codes = codes;
      _audit = audit;
    });
  }

  Future<void> _issue() async {
    final result = await showDialog<IssuerCode>(context: context, builder: (_) => const IssueDialog());
    if (result != null) {
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إصدار الرمز. انسخه وأرسله عبر واتساب.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final unused = _codes.where((c) => c.status == 'unused').length;
    final used = _codes.where((c) => c.status == 'used').length;
    final cancelled = _codes.where((c) => c.status == 'cancelled').length;
    return Scaffold(
      appBar: AppBar(title: const Text('إصدار رموز مِعيار - المطور فقط'), bottom: TabBar(controller: _tab, tabs: const [Tab(text: 'الرموز'), Tab(text: 'سجل العمليات')])),
      floatingActionButton: FloatingActionButton.extended(onPressed: _issue, icon: const Icon(Icons.add), label: const Text('إصدار رمز جديد')),
      body: TabBarView(
        controller: _tab,
        children: [
          Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [_stat('غير مستخدم', unused, Colors.orange), _stat('مستخدم', used, Colors.green), _stat('ملغى', cancelled, Colors.red)]),
                const SizedBox(height: 8),
                TextField(decoration: const InputDecoration(labelText: 'بحث عن رمز أو مشتري أو هاتف', border: OutlineInputBorder(), prefixIcon: Icon(Icons.search)), onChanged: (v) {
                  _query = v;
                  _load();
                }),
              ]),
            ),
            Expanded(
              child: _codes.isEmpty
                  ? const Center(child: Text('لا توجد رموز بعد.'))
                  : ListView.builder(
                      itemCount: _codes.length,
                      itemBuilder: (_, i) {
                        final c = _codes[i];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ListTile(
                            title: Text(c.code, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold)),
                            subtitle: Text('${c.buyerName.isEmpty ? 'بدون اسم' : c.buyerName} • ${c.buyerPhone} • ${c.amount} ر.ي • ${c.createdAt.substring(0, 10)}\nالحالة: ${c.status == 'unused' ? 'غير مستخدم' : c.status == 'used' ? 'مستخدم' : 'ملغى'} • تأكيد الدفع: ${c.paymentConfirmedAt ?? '-'}'),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) async {
                                if (v == 'copy') {
                                  await Clipboard.setData(ClipboardData(text: c.code));
                                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرمز')));
                                } else if (v == 'whatsapp') {
                                  final msg = 'رمز تفعيل تطبيق مِعيار الخاص بك: ${c.code}\nأدخله في التطبيق لتفعيله بشكل دائم.';
                                  final uri = Uri.parse('https://wa.me/${c.buyerPhone.replaceAll(RegExp(r'[^0-9]'), '')}?text=${Uri.encodeComponent(msg)}');
                                  if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
                                } else if (v == 'used') {
                                  await IssuerDb.updateStatus(c, 'used', 'تم تعليم الرمز كمستخدم من قبل المطور');
                                  await _load();
                                } else if (v == 'cancelled') {
                                  await IssuerDb.updateStatus(c, 'cancelled', 'ألغاه المطور');
                                  await _load();
                                }
                              },
                              itemBuilder: (_) => const [PopupMenuItem(value: 'copy', child: Text('نسخ الرمز')), PopupMenuItem(value: 'whatsapp', child: Text('إرسال عبر واتساب')), PopupMenuItem(value: 'used', child: Text('تعليم كمستخدم')), PopupMenuItem(value: 'cancelled', child: Text('إلغاء الرمز'))],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ]),
          ListView.builder(
            itemCount: _audit.length,
            itemBuilder: (_, i) {
              final a = _audit[i];
              return ListTile(title: Text('${a['action']} - رمز #${a['codeId']}'), subtitle: Text('${a['at']} • ${a['detail'] ?? ''}'));
            },
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, int count, Color color) {
    return Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(8), child: Column(children: [Text('$count', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)), Text(label)]))));
  }
}

class IssueDialog extends StatefulWidget {
  const IssueDialog({super.key});
  @override
  State<IssueDialog> createState() => _IssueDialogState();
}

class _IssueDialogState extends State<IssueDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  bool _confirmed = false;
  String _paymentDate = DateTime.now().toIso8601String().substring(0, 10);
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إصدار رمز جديد - 200 ريال يمني'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المشتري (اختياري)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم هاتف المشتري (اختياري)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _notes, decoration: const InputDecoration(labelText: 'ملاحظات', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(readOnly: true, decoration: InputDecoration(labelText: 'تاريخ تأكيد وصول المبلغ', hintText: _paymentDate, border: const OutlineInputBorder()), onTap: () async {
              final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2025), lastDate: DateTime(2030));
              if (d != null) setState(() => _paymentDate = d.toIso8601String().substring(0, 10));
            }),
            const SizedBox(height: 10),
            CheckboxListTile(value: _confirmed, onChanged: (v) => setState(() => _confirmed = v ?? false), title: const Text('أؤكد وصول مبلغ 200 ريال يمني فعلياً إلى حسابي', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)), subtitle: const Text('لا تُصدر رمزاً قبل التأكد من وصول المبلغ.')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        ElevatedButton(
          onPressed: !_confirmed
              ? null
              : () async {
                  final code = generateActivationCode();
                  final rec = IssuerCode(code: code, codeHash: hashCodeForStorage(code), buyerName: _name.text.trim(), buyerPhone: _phone.text.trim(), amount: 200, status: 'unused', createdAt: DateTime.now().toIso8601String(), paymentConfirmedAt: _paymentDate, notes: _notes.text.trim());
                  await IssuerDb.insertCode(rec, 'إصدار بعد تأكيد وصول 200 ر.ي بتاريخ $_paymentDate');
                  if (context.mounted) Navigator.pop(context, rec);
                },
          child: const Text('إصدار الرمز'),
        ),
      ],
    );
  }
}