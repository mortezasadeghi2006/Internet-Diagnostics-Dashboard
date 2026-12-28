import 'package:flutter/material.dart';

import '../../services/network_tools_service.dart';
import 'tool_shell.dart';

/// جستجوی DNS یک دامنه و نمایش آی‌پی‌ها و زمان پاسخ.
class DnsTool extends StatefulWidget {
  const DnsTool({super.key});

  @override
  State<DnsTool> createState() => _DnsToolState();
}

class _DnsToolState extends State<DnsTool> {
  final _controller = TextEditingController();
  final _service = NetworkToolsService();
  bool _busy = false;
  DnsResult? _result;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final host = _controller.text.trim();
    if (host.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _service.dnsLookup(host);
      if (!mounted) return;
      setState(() => _result = result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'دامنه پیدا نشد یا DNS پاسخ نداد.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ToolShell(
      title: 'جستجوی DNS',
      icon: Icons.dns_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToolInputRow(
            controller: _controller,
            hint: 'example.com',
            buttonLabel: 'جستجو',
            busy: _busy,
            onRun: _run,
          ),
          if (_error != null) ToolError(_error!),
          if (_result != null) ...[
            const SizedBox(height: 10),
            Text(
              '${_result!.addresses.length} رکورد در ${_result!.elapsedMs} میلی‌ثانیه',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 4),
            for (final address in _result!.addresses)
              CopyableRow(
                label: address.contains(':') ? 'IPv6' : 'IPv4',
                value: address,
              ),
          ],
        ],
      ),
    );
  }
}
