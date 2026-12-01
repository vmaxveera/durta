import 'package:flutter/material.dart';

import '../api.dart';
import '../checkout.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';

/// Money between the driver and the company:
///  - wallet below zero: commission owed from cash trips - pay it by UPI here;
///  - wallet above zero: money the company owes - ask for a payout to your UPI ID or bank account.
class PayoutScreen extends StatefulWidget {
  const PayoutScreen({super.key});

  @override
  State<PayoutScreen> createState() => _PayoutScreenState();
}

class _PayoutScreenState extends State<PayoutScreen> {
  final Checkout _checkout = Checkout();
  final _amount = TextEditingController();
  final _upi = TextEditingController();
  final _accName = TextEditingController();
  final _accNo = TextEditingController();
  final _ifsc = TextEditingController();
  final _bank = TextEditingController();
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _checkout.dispose();
    for (final c in [_amount, _upi, _accName, _accNo, _ifsc, _bank]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(String k) => ((_data?[k] as num?) ?? 0).toDouble();

  void _fill(Map<String, dynamic> d) {
    final det = (d['details'] as Map?) ?? {};
    _upi.text = '${det['upi'] ?? ''}';
    _accName.text = '${det['account_name'] ?? ''}';
    _accNo.text = '${det['account_no'] ?? ''}';
    _ifsc.text = '${det['ifsc'] ?? ''}';
    _bank.text = '${det['bank'] ?? ''}';
    final avail = ((d['available'] as num?) ?? 0).toDouble();
    _amount.text = avail > 0 ? avail.toStringAsFixed(avail == avail.roundToDouble() ? 0 : 2) : '';
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await Api.get('driver/payout') as Map<String, dynamic>;
      if (!mounted) return;
      _fill(d);
      setState(() {
        _data = d;
        _editing = d['pay_to'] == null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _run(Future<Map<String, dynamic>?> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      final d = await action();
      if (!mounted) return;
      if (d != null) {
        _fill(d);
        setState(() => _data = d);
      } else {
        await _load();
      }
      if (mounted) toast(context, tr(done));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _payDues() => _run(() async {
        final r = await Api.post('driver/wallet/pay') as Map<String, dynamic>;
        await _checkout.pay(r['checkout'] as Map<String, dynamic>);
        return null;
      }, 'Payment received. Thank you!');

  Future<void> _saveDetails() => _run(() async {
        final d = await Api.put('driver/payout', {
          'upi': _upi.text.trim(),
          'account_name': _accName.text.trim(),
          'account_no': _accNo.text.trim(),
          'ifsc': _ifsc.text.trim(),
          'bank': _bank.text.trim(),
        }) as Map<String, dynamic>;
        _editing = false;
        return d;
      }, 'Payout details saved.');

  Future<void> _request() => _run(() async {
        final amount = double.tryParse(_amount.text.trim()) ?? 0;
        return await Api.post('driver/payout/request', {'amount': amount}) as Map<String, dynamic>;
      }, 'Payout requested. The office will send it soon.');

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_data == null) {
      body = Center(
        child: _error == null
            ? const CircularProgressIndicator(color: kYellow)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr(_error!), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: Text(tr('Try again'))),
                ]),
              ),
      );
    } else {
      final owed = _num('owed');
      final balance = _num('wallet_balance');
      final pending = _data!['pending'] as Map<String, dynamic>?;
      final requests = ((_data!['requests'] as List?) ?? []).cast<Map<String, dynamic>>();
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Wallet'), style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 4),
                Text(tr(money(balance)),
                    style: TextStyle(color: balance < 0 ? const Color(0xFFFF8A80) : kYellow, fontSize: 34, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  tr(owed > 0
                      ? 'You owe ${money(owed)} in commission from cash trips.'
                      : balance > 0
                          ? 'The company owes you this from trips paid in the app.'
                          : 'You are all settled.'),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                if (owed > 0) ...[
                  const SizedBox(height: 14),
                  if (_data!['online_payment_enabled'] == true)
                    ElevatedButton(onPressed: _busy ? null : _payDues, child: Text(tr('Pay ${money(owed)} by UPI')))
                  else
                    Text(tr('Pay at the office to clear it.'), style: const TextStyle(color: Colors.white70)),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            if (pending != null)
              Panel(
                child: Text(tr('Payout of ${money(((pending['amount'] as num?) ?? 0).toDouble())} requested. The office will send it to ${pending['pay_to']}.')),
              )
            else if (balance > 0)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('Get paid'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(tr('Smallest payout: ${money(_num('min_amount'))}'), style: const TextStyle(color: kMute, fontSize: 13)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: fieldDeco(tr('Amount'), prefix: '${Session.currency} '),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _busy || _data!['pay_to'] == null ? null : _request,
                    child: Text(tr('Ask for payout')),
                  ),
                  if (_data!['pay_to'] == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('Add your UPI ID or bank account below first.'), style: const TextStyle(color: kMute, fontSize: 13)),
                    ),
                ]),
              ),
            const SizedBox(height: 12),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(tr('Payout details'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  if (!_editing) TextButton(onPressed: () => setState(() => _editing = true), child: Text(tr('Change'))),
                ]),
                if (!_editing)
                  Text(tr('${_data!['pay_to'] ?? ''}'))
                else ...[
                  Text(tr('A UPI ID is quickest. Or give a bank account.'), style: const TextStyle(color: kMute, fontSize: 13)),
                  const SizedBox(height: 10),
                  TextField(controller: _upi, keyboardType: TextInputType.emailAddress, decoration: fieldDeco(tr('UPI ID'), hint: 'name@okaxis')),
                  const SizedBox(height: 10),
                  TextField(controller: _accName, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Account holder name'))),
                  const SizedBox(height: 10),
                  TextField(controller: _accNo, keyboardType: TextInputType.number, decoration: fieldDeco(tr('Account number'))),
                  const SizedBox(height: 10),
                  TextField(controller: _ifsc, textCapitalization: TextCapitalization.characters, decoration: fieldDeco(tr('IFSC code'))),
                  const SizedBox(height: 10),
                  TextField(controller: _bank, textCapitalization: TextCapitalization.words, decoration: fieldDeco(tr('Bank name'))),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: _busy ? null : _saveDetails, child: Text(tr('Save'))),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            if (requests.isNotEmpty) ...[
              Text(tr('Payout history'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              for (final r in requests)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kLine))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(r['status'] == 'paid' ? 'Paid' : r['status'] == 'rejected' ? 'Declined' : 'Waiting'),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(tr(niceDate('${r['created_at']}')), style: const TextStyle(color: kMute, fontSize: 13)),
                        if ((r['reference'] ?? r['note']) != null)
                          Text(tr('${r['reference'] ?? ''} ${r['note'] ?? ''}'.trim()), style: const TextStyle(color: kMute, fontSize: 13)),
                      ]),
                    ),
                    Text(tr(money(((r['amount'] as num?) ?? 0).toDouble())), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                ),
            ],
          ],
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: Text(tr('Pay or get paid'))), body: AbsorbPointer(absorbing: _busy, child: body));
  }
}
