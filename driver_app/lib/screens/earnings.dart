import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../i18n.dart';
import 'payout.dart';

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  bool _loading = true;
  String? _error;
  Period? _today, _week, _month;
  double _wallet = 0, _minWallet = 0;
  List<WalletTx> _txs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.get('driver/earnings') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _today = Period.fromJson(r['today'] as Map<String, dynamic>);
        _week = Period.fromJson(r['week'] as Map<String, dynamic>);
        _month = Period.fromJson(r['month'] as Map<String, dynamic>);
        _wallet = (r['wallet_balance'] as num).toDouble();
        _minWallet = (r['min_wallet'] as num).toDouble();
        _txs = ((r['transactions'] as List?) ?? []).map((e) => WalletTx.fromJson(e as Map<String, dynamic>)).toList();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: kYellow));
    } else if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text(tr(_error!), textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _load, child: Text(tr('Try again')))],
          ),
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(child: _periodCard('Today', _today!)),
                const SizedBox(width: 8),
                Expanded(child: _periodCard('This week', _week!)),
                const SizedBox(width: 8),
                Expanded(child: _periodCard('This month', _month!)),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Wallet'), style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 4),
                  Text(tr(money(_wallet)), style: TextStyle(color: _wallet < 0 ? const Color(0xFFFF8A80) : kYellow, fontSize: 34, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    tr(_wallet < 0
                        ? 'You owe this much commission from cash trips. If it goes below ${money(_minWallet)} you cannot go online until you pay it.'
                        : 'The company owes you this from trips paid in the app.'),
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PayoutScreen()));
                      _load();
                    },
                    child: Text(tr(_wallet < 0 ? 'Pay dues' : 'Get paid')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(tr('Wallet history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
                          Text(tr(t.reason.isEmpty ? 'Wallet' : '${t.reason[0].toUpperCase()}${t.reason.substring(1)}'), style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(tr(niceDate(t.createdAt)), style: const TextStyle(color: kMute, fontSize: 13)),
                        ],
                      ),
                    ),
                    Text(tr('${t.amount >= 0 ? '+' : ''}${money(t.amount)}'), style: TextStyle(fontWeight: FontWeight.w800, color: t.amount >= 0 ? kGreen : kRed)),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: Text(tr('Earnings & wallet'))), body: body);
  }

  Widget _periodCard(String label, Period p) => Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(label), style: const TextStyle(color: kMute, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(child: Text(tr(money(p.earned)), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            Text(tr('${p.trips} trip${p.trips == 1 ? '' : 's'}'), style: const TextStyle(fontSize: 13)),
            if (p.commission > 0) Text(tr('Commission ${money(p.commission + p.gst)}${p.gst > 0 ? ' incl. GST' : ''}'), style: const TextStyle(fontSize: 11, color: kMute)),
          ],
        ),
      );
}
