import 'package:flutter/material.dart';

import '../../constants.dart';
import '../../services/network_tools_service.dart';
import 'tool_shell.dart';

/// بررسی باز بودن پورت‌های رایج یک هاست با نتیجه تدریجی.
class PortCheckerTool extends StatefulWidget {
  const PortCheckerTool({super.key});

  @override
  State<PortCheckerTool> createState() => _PortCheckerToolState();
}

class _PortCheckerToolState extends State<PortCheckerTool> {
  final _controller = TextEditingController();
  final _service = NetworkToolsService();
  bool _busy = false;
  final List<PortResult> _results = [];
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
      _results.clear();
    });
    try {
      await _service.checkPorts(
        host,
        onResult: (result) {
          if (mounted) setState(() => _results.add(result));
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'بررسی پورت‌ها کامل نشد.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openCount = _results.where((r) => r.open).length;
    return ToolShell(
      title: 'بررسی پورت‌های رایج',
      icon: Icons.door_front_door_rounded,
      color: kAmber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToolInputRow(
            controller: _controller,
            hint: 'example.com',
            buttonLabel: 'بررسی',
            busy: _busy,
            onRun: _run,
          ),
          const SizedBox(height: 8),
          const Text(
            'فقط روی سرورهای خودت یا با اجازه صاحبش استفاده کن.',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '$openCount پورت باز از ${_results.length} پورت بررسی‌شده',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final result in _results)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (result.open ? kGreen : Colors.white).withValues(
                        alpha: result.open ? 0.14 : 0.05,
                      ),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: (result.open ? kGreen : Colors.white24)
                            .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      '${result.port} ${result.service}'
                      '${result.open ? ' • ${result.elapsedMs}ms' : ''}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11,
                        color: result.open ? kGreen : Colors.white38,
                        fontWeight: result.open
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (_error != null) ToolError(_error!),
        ],
      ),
    );
  }
}
