import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';

/// v2.0: chat with the other person on the ride. Checks for new messages every 4 seconds while open.
class ChatScreen extends StatefulWidget {
  /// rides/{id}/messages (rider app) or driver/rides/{id}/messages (driver app)
  final String path;
  final String title;
  const ChatScreen({super.key, required this.path, required this.title});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  List<Map<String, dynamic>> _messages = [];
  List<String> _quick = [];
  bool _canSend = true;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _show(dynamic r) {
    final m = r as Map<String, dynamic>;
    final list = ((m['messages'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final grew = list.length != _messages.length;
    setState(() {
      _messages = list;
      _quick = ((m['quick_replies'] as List?) ?? []).map((e) => '$e').toList();
      _canSend = m['can_send'] == true;
      _loading = false;
    });
    if (grew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }
  }

  Future<void> _load() async {
    try {
      final r = await Api.get(widget.path);
      if (mounted) _show(r);
    } on ApiException {
      // try again on the next round
    }
  }

  /// Quick replies are sent in English, so each phone shows them in its own language.
  Future<void> _send(String text) async {
    final body = text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final r = await Api.post(widget.path, {'body': body});
      _text.clear();
      if (mounted) _show(r);
    } on ApiException catch (e) {
      if (mounted) toast(context, tr(e.message));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: kYellow))
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(tr('No messages yet. Type one, or tap a quick reply.'), textAlign: TextAlign.center, style: const TextStyle(color: kMute)),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) => _bubble(_messages[i]),
                      ),
          ),
          if (_canSend && _quick.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final q in _quick)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(label: Text(tr(q)), onPressed: _sending ? null : () => _send(q)),
                    ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: _canSend
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            maxLength: 300,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _send,
                            decoration: InputDecoration(
                              hintText: tr('Type a message'),
                              counterText: '',
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk),
                          onPressed: _sending ? null : () => _send(_text.text),
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(tr('The chat has ended.'), style: const TextStyle(color: kMute)),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = m['mine'] == true;
    final at = '${m['at'] ?? ''}';
    final time = at.length >= 16 ? at.substring(11, 16) : '';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFFFFE9A8) : Colors.white,
          border: Border.all(color: mine ? const Color(0xFFF3D77A) : kLine),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('${m['body'] ?? ''}'), style: const TextStyle(fontSize: 15)),
            Text('$time${mine && m['read'] == true ? '  ✓✓' : ''}', style: const TextStyle(fontSize: 11, color: kMute)),
          ],
        ),
      ),
    );
  }
}
