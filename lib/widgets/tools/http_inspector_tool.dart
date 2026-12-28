import 'package:flutter/material.dart';

import '../../constants.dart';
import '../../services/network_tools_service.dart';
import 'tool_shell.dart';

/// بازرسی وضعیت و هدرهای پاسخ یک آدرس، با شمارش ریدایرکت‌ها.
class HttpInspectorTool extends StatefulWidget {
  const HttpInspectorTool({super.key});

  @override
  State<HttpInspectorTool> createState() => _HttpInspectorToolState();
}

class _HttpInspectorToolState extends State<HttpInspectorTool> {
  final _controller = TextEditingController();
  final _service = NetworkToolsService();
  bool _busy = false;
  HttpInspectResult? _result;
  String? _error;

  static const _interestingHeaders = [
    'server',
    'content-type',
    'content-length',
    'cache-control',
    'cf-ray',
    'x-powered-by',
    'strict-transport-security',
    'date',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final url = _controller.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _service.inspectHttp(url);
      if (!mounted) return;
      setState(() => _result = result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'آدرس پاسخ نداد یا معتبر نیست.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color _statusColor(int code) {
    if (code >= 200 && code < 300) return kGreen;
    if (code >= 300 && code < 400) return kCyan;
    if (code >= 400 && code < 500) return kAmber;
    return kRed;
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ToolShell(
      title: 'بازرسی هدر و وضعیت HTTP',
      icon: Icons.http_rounded,
      color: const Color(0xFFB388FF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToolInputRow(
            controller: _controller,
            hint: 'https://example.com',
            buttonLabel: 'بازرسی',
            busy: _busy,
            onRun: _run,
          ),
          if (_error != null) ToolError(_error!),
          if (result != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(result.statusCode)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _statusColor(result.statusCode)
                          .withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    '${result.statusCode}',
                    style: TextStyle(
                      color: _statusColor(result.statusCode),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${result.elapsedMs} میلی‌ثانیه • '
                    '${result.redirectCount} ریدایرکت',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            CopyableRow(label: 'آدرس نهایی', value: result.finalUrl),
            for (final name in _interestingHeaders)
              if (result.headers[name] != null)
                CopyableRow(label: name, value: result.headers[name]!),
          ],
        ],
      ),
    );
  }
}
