import 'package:flutter/material.dart';
import 'package:marfeel_sdk/marfeel_sdk.dart';

/// Lists the newsletters of the site, reads the sample of the first one and
/// subscribes an email to it.
class NewslettersScreen extends StatefulWidget {
  const NewslettersScreen({super.key});

  @override
  State<NewslettersScreen> createState() => _NewslettersScreenState();
}

class _NewslettersScreenState extends State<NewslettersScreen> {
  final _email = TextEditingController();
  List<Newsletter> _listed = const [];
  String _result = '—';

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(String pending, Future<String> Function() call) async {
    setState(() => _result = pending);
    String text;
    try {
      text = await call();
    } on NewsletterException catch (e) {
      text = 'Error (status ${e.status ?? 'none'}): ${e.message}';
    } catch (e) {
      text = 'Error: $e';
    }
    if (mounted) setState(() => _result = text);
  }

  void _list() => _run('Loading…', () async {
        final list = await Newsletters.getNewsletters();
        _listed = list;
        if (list.isEmpty) return 'No newsletters listed';
        return list
            .map((n) =>
                '${n.name} (${n.id}): ${n.state ?? 'no state'}${n.subscribersOnly ? ' [subscribers only]' : ''}')
            .join('\n');
      });

  void _sample() {
    if (_listed.isEmpty) {
      setState(() => _result = 'Tap List first');
      return;
    }
    final first = _listed.first;
    _run('Loading…', () async {
      final html = await Newsletters.getSampleEdition(first.id);
      final head = html.length > 300 ? html.substring(0, 300) : html;
      return 'Sample of ${first.name}: ${html.length} characters\n$head';
    });
  }

  void _subscribe() {
    if (_listed.isEmpty) {
      setState(() => _result = 'Tap List first');
      return;
    }
    final first = _listed.first;
    _run('Subscribing…', () async {
      final results =
          await Newsletters.subscribe([first.id], _email.text.trim());
      return results.map((r) => '${r.id}: ${r.status}').join('\n');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Newsletters')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'List the newsletters of the site, read the sample of the first '
            'one and subscribe an email to it. The state shows only when the '
            'CDP knows the reader.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            children: [
              FilledButton(onPressed: _list, child: const Text('List')),
              FilledButton(onPressed: _sample, child: const Text('Sample')),
              FilledButton(
                  onPressed: _subscribe, child: const Text('Subscribe')),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.black12,
            child: Text(_result,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
