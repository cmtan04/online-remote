import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';

/// Bottom sheet nhập văn bản từ bàn phím điện thoại gửi sang thiết bị.
class KeyboardSheet extends StatefulWidget {
  const KeyboardSheet({super.key});

  @override
  State<KeyboardSheet> createState() => _KeyboardSheetState();
}

class _KeyboardSheetState extends State<KeyboardSheet> {
  final _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _send() {
    final text = _textCtrl.text;
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.spaceMd,
        AppTokens.spaceMd,
        AppTokens.spaceMd,
        AppTokens.spaceMd + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Nhập văn bản gửi lên thiết bị',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppTokens.spaceMd),
          TextField(
            controller: _textCtrl,
            autofocus: true,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: const InputDecoration(
              hintText: 'Nhập từ khóa tìm kiếm hoặc URL...',
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          FilledButton.icon(
            onPressed: _send,
            icon: const Icon(Icons.send),
            label: const Text('Gửi'),
          ),
        ],
      ),
    );
  }
}
