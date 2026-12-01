import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../checkout.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../i18n.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final Checkout _checkout = Checkout();
  double _balance = Session.profile?.wallet ?? 0;
  List<WalletTx> _txs = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _checkout.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('wallet') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _balance = (r['balance'] as num).toDouble();
        _txs = ((r['transactions'] as List?) ?? []).map((e) => WalletTx.fromJson(e as Map<String, dynamic>)).toList();
      });
      Session.refreshProfile().then((_) {}, onError: (_) {});
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addMoney() async {
    final input = TextEditingController(text: '200');
    final amount = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Add money')),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: fieldDeco(tr('Amount (10 to 10,000)'), prefix: '${Session.currency} '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.of(c).pop(int.tryParse(input.text)), child: Text(tr('Continue'))),
        ],
      ),
    );
    if (amount == null || !mounted) return;
    if (amount < 10 || amount > 10000) {
      toast(context, tr('Enter an amount between 10 and 10,000.'));
      return;
    }
    setState(() => _busy = true);
    try {
      final options = await Api.post('wallet/topup', {'amount': amount}) as Map<String, dynamic>;
      await _checkout.pay(options);
      if (mounted) toast(context, tr('Money added to your wallet.'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPayOnline = Session.config?.onlinePayment == true;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Wallet'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kYellow))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Balance'), style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 4),
                      Text(tr(money(_balance)), style: const TextStyle(color: kYellow, fontSize: 34, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 14),
                      if (canPayOnline)
                        ElevatedButton(onPressed: _busy ? null : _addMoney, child: Text(tr(_busy ? 'Please wait...' : 'Add money')))
                      else
                        Text(tr('Adding money is not available yet.'), style: TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(tr('History'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                if (_txs.isEmpty) Text(tr('No wallet activity yet.'), style: TextStyle(color: kMute)),
                for (final t in _txs)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kLine))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr(t.reason.isEmpty ? 'Wallet' : '${t.reason[0].toUpperCase()}${t.reason.substring(1)}'),
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(tr(niceDate(t.createdAt)), style: const TextStyle(color: kMute, fontSize: 13)),
                            ],
                          ),
                        ),
                        Text(tr('${t.amount >= 0 ? '+' : '-'}${money(t.amount.abs())}'),
                            style: TextStyle(fontWeight: FontWeight.w800, color: t.amount >= 0 ? kGreen : kRed)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
