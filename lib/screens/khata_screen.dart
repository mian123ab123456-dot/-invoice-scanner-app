import 'package:flutter/material.dart';
import '../db/invoice_dao.dart';
import '../db/lookup_dao.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../utils/money.dart';
import 'common.dart';

class KhataScreen extends StatefulWidget {
  const KhataScreen({super.key});
  @override
  State<KhataScreen> createState() => _KhataState();
}

class _KhataState extends State<KhataScreen> {
  List<(Customer, int)> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = <(Customer, int)>[];
    for (final c in await LookupDao().customers()) {
      rows.add((c, await InvoiceDao().customerBalance(c.id!)));
    }
    if (mounted) setState(() => _rows = rows);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppStrings.t('khata'))),
        body: ListView(children: [
          for (final (c, balance) in _rows)
            ListTile(
              title: Text(c.name),
              subtitle: Text(c.phone),
              trailing: Text(formatPaisa(balance)),
              onTap: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => _Ledger(c)));
                await _load();
              },
            ),
        ]),
      );
}

class _Ledger extends StatefulWidget {
  final Customer customer;
  const _Ledger(this.customer);
  @override
  State<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends State<_Ledger> {
  List<Map<String, Object?>> _bills = [], _payments = [];
  int _balance = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final dao = LookupDao(), id = widget.customer.id!;
    final bills = await dao.customerBills(id);
    final payments = await dao.customerPayments(id);
    final balance = await InvoiceDao().customerBalance(id);
    if (!mounted) return;
    setState(() {
      _bills = bills;
      _payments = payments;
      _balance = balance;
    });
  }

  Future<void> _pay() async {
    final text = await askValue(context, AppStrings.t('received'));
    if (text == null) return;
    try {
      await InvoiceDao().addCustomerPayment(
          widget.customer.id!, parsePaisa(text) ?? 0, 'cash');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.customer.name)),
        floatingActionButton: FloatingActionButton(
            onPressed: _pay, child: const Icon(Icons.payments)),
        body: ListView(children: [
          ListTile(
              title: Text(AppStrings.t('balance')),
              trailing: Text(formatPaisa(_balance))),
          const Divider(),
          for (final b in _bills)
            ListTile(
              title: Text(b['number'] as String),
              subtitle: Text(AppStrings.t(b['status'] as String)),
              trailing: Text(formatPaisa(b['total'] as int)),
              onTap: () async {
                await Navigator.pushNamed(context, '/preview',
                    arguments: b['id'] as int);
                await _load();
              },
            ),
          const Divider(),
          for (final p in _payments)
            ListTile(
              leading: const Icon(Icons.payments),
              title: Text(formatPaisa(p['amount'] as int)),
              subtitle: Text(
                  '${(p['date'] as String).substring(0, 10)} • ${p['method']} • ${p['number']}'),
            ),
        ]),
      );
}
