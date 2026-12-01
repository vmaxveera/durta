import 'package:flutter/material.dart';

import '../api.dart';
import '../checkout.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../i18n.dart';

/// Captain passes: pay a fixed price for a day or a week and keep the whole fare, with no commission.
class PassesScreen extends StatefulWidget {
  const PassesScreen({super.key});

  @override
  State<PassesScreen> createState() => _PassesScreenState();
}

class _PassesScreenState extends State<PassesScreen> {
  final Checkout _checkout = Checkout();
  Map<String, dynamic>? _data;
  bool _busy = false;
  String? _error;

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
      final r = await Api.get('driver/passes') as Map<String, dynamic>;
      if (mounted) setState(() => _data = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _buy(Map<String, dynamic> plan) async {
    final wallet = ((_data?['wallet_balance'] ?? 0) as num).toDouble();
    final price = (plan['price'] as num).toDouble();
    final online = _data?['online_payment_enabled'] == true;
    final method = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(tr('${plan['name']}  ·  ${money(price)}'), style: const TextStyle(fontWeight: FontWeight.w800))),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(tr('Pay from my wallet')),
              subtitle: Text(tr('Wallet: ${money(wallet)}')),
              enabled: wallet >= price,
              onTap: () => Navigator.of(c).pop('wallet'),
            ),
            if (online)
              ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: Text(tr('Pay by UPI / card')),
                onTap: () => Navigator.of(c).pop('online'),
              ),
            if (!online && wallet < price)
              ListTile(title: Text(tr('Not enough in your wallet. Pay at the office to get a pass.'), style: TextStyle(color: kMute))),
          ],
        ),
      ),
    );
    if (method == null) return;
    setState(() => _busy = true);
    try {
      final r = await Api.post('driver/passes/buy', {'plan_id': plan['id'], 'method': method}) as Map<String, dynamic>;
      if (r['checkout'] is Map<String, dynamic>) {
        await _checkout.pay(r['checkout'] as Map<String, dynamic>);
        await _load();
      } else {
        setState(() => _data = r);
      }
      if (mounted) toast(context, tr('Pass added. No commission while it is active.'));
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    Widget body;
    if (d == null) {
      body = Center(child: _error != null ? Text(tr(_error!)) : const CircularProgressIndicator(color: kYellow));
    } else {
      final info = PassInfo.fromJson(d);
      final plans = ((d['plans'] as List?) ?? []).cast<Map<String, dynamic>>();
      final history = ((d['history'] as List?) ?? []).cast<Map<String, dynamic>>().map(PassView.fromJson).toList();
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(info.active != null ? 'Pass active' : 'No active pass'), style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 4),
                  Text(
                    tr(info.active != null ? 'No commission until ${niceDate(info.coveredUntil ?? info.active!.endsAt)}' : (info.required ? 'You need a pass to go online' : 'You pay commission on each trip')),
                    style: const TextStyle(color: kYellow, fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(tr(info.modelLabel), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!info.offered)
              Text(tr('Passes are not offered for your vehicle right now. You pay the usual commission.'), style: TextStyle(color: kMute))
            else ...[
              Text(tr('Buy a pass'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              Text(tr('Keep the whole fare on every trip, including parcels. A pass bought now starts when your current one ends.'),
                  style: TextStyle(color: kMute, fontSize: 13)),
              const SizedBox(height: 10),
              for (final p in plans)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('${p['name']}'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              Text(tr('${p['days']} day${p['days'] == 1 ? '' : 's'}'), style: const TextStyle(color: kMute)),
                            ],
                          ),
                        ),
                        Text(tr(money((p['price'] as num).toDouble())), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(80, 44)),
                          onPressed: _busy ? null : () => _buy(p),
                          child: Text(tr('Buy')),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            if (history.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tr('My passes'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              for (final h in history)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kLine))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(tr('${h.name}\n${niceDate(h.startsAt)} → ${niceDate(h.endsAt)}'), style: const TextStyle(fontSize: 13)),
                      ),
                      Text(tr(h.price > 0 ? money(h.price) : 'Free'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: Text(tr('Passes'))), body: body);
  }
}
