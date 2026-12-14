import 'package:flutter/material.dart';
import 'package:looka_sign/looka_sign.dart';

void main() => runApp(const MaterialApp(title: 'LOOKA Sign example', home: Home()));

/// Paste a signUrl created by your server, then sign. Real apps get the link from their backend.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final _url = TextEditingController(text: const String.fromEnvironment('SIGN_URL'));
  String _result = '';

  Future<void> _sign() async {
    final result = await LookaSign.open(context, SignRequest(_url.text.trim()));
    // A hint only: ask your server to confirm before acting on SIGNED.
    setState(() => _result = '${result.status.name}\nrequestId=${result.requestId}\n'
        'externalRef=${result.externalRef}\nreason=${result.reason}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('LOOKA Sign example')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _url, decoration: const InputDecoration(labelText: 'signUrl')),
            const SizedBox(height: 16),
            FilledButton(onPressed: _sign, child: const Text('Sign')),
            const SizedBox(height: 16),
            Text(_result, key: const Key('result')),
          ]),
        ),
      );
}
