import 'package:flutter/material.dart';

import '../../constants.dart';
import '../../services/network_tools_service.dart';
import 'tool_shell.dart';

/// پینگ TCP به یک هاست و پورت مشخص با آمار کمینه/میانگین/بیشینه/جیتر.
class TcpPingTool extends StatefulWidget {
  const TcpPingTool({super.key});

  @override
  State<TcpPingTool> createState() => _TcpPingToolState();
}

class _TcpPingToolState extends State<TcpPingTool> {
  final _hostController = TextEditingController();
  final _portController = TextEditingController(text: '443');
  final _service = NetworkToolsService();
  bool _busy = false;
  final List<int?> _liveSamples = [];
  TcpPingResult? _result;
  String? _error;

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final host = _hostController.text.trim();
    final port = int.tryParse(_portController.text.trim());
    if (host.isEmpty || port == null || port < 1 || port > 65535) {
      setState(() => _error = 'هاست و پورت معتبر وارد کن (پورت ۱ تا ۶۵۵۳۵).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _liveSamples.clear();
    });
    try {
      final result = await _service.tcpPing(
        host,
        port,
        onSample: (ms) {
          if (mounted) setState(() => _liveSamples.add(ms));
        },
      );
      if (!mounted) return;
      setState(() => _result = result);
      if (result.samplesMs.isEmpty) {
        setState(
          () => _error = 'هیچ اتصالی برقرار نشد؛ هاست یا پورت در دسترس نیست.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'خطا در برقراری اتصال.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ToolShell(
      title: 'پینگ TCP',
      icon: Icons.network_ping_rounded,
      color: kGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _hostController,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'example.com',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: TextField(
                  controller: _portController,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: '443',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _run,
                style: FilledButton.styleFrom(
                  backgroundColor: kGreen,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black87,
                        ),
                      )
                    : const Text(
                        'پینگ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
          if (_liveSamples.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sample in _liveSamples)
                  Chip(
                    label: Text(
                      sample == null ? '✕' : '$sample ms',
                      style: TextStyle(
                        fontSize: 11,
                        color: sample == null ? kRed : kGreen,
                      ),
                    ),
                    backgroundColor: (sample == null ? kRed : kGreen)
                        .withValues(alpha: 0.12),
                    side: BorderSide(
                      color: (sample == null ? kRed : kGreen).withValues(
                        alpha: 0.35,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          if (_result != null && _result!.samplesMs.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'کمینه ${_result!.minMs} • میانگین ${_result!.avgMs!.toStringAsFixed(1)} • '
              'بیشینه ${_result!.maxMs} • جیتر ${_result!.jitterMs.toStringAsFixed(1)} ms'
              '${_result!.failures > 0 ? ' • ${_result!.failures} ناموفق' : ''}',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (_error != null) ToolError(_error!),
        ],
      ),
    );
  }
}
