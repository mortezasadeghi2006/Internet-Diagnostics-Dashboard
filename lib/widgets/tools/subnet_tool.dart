import 'package:flutter/material.dart';

import '../../constants.dart';
import '../../core/speed_math.dart';
import 'tool_shell.dart';

/// ماشین‌حساب زیرشبکه IPv4 از ورودی CIDR.
class SubnetTool extends StatefulWidget {
  const SubnetTool({super.key});

  @override
  State<SubnetTool> createState() => _SubnetToolState();
}

class _SubnetToolState extends State<SubnetTool> {
  final _controller = TextEditingController(text: '192.168.1.10/24');
  SubnetInfo? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _calculate() {
    final info = calculateSubnet(_controller.text);
    setState(() {
      _result = info;
      _error = info == null
          ? 'ورودی معتبر نیست؛ مثل 192.168.1.10/24 وارد کن.'
          : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _result;
    return ToolShell(
      title: 'ماشین‌حساب زیرشبکه (Subnet)',
      icon: Icons.account_tree_rounded,
      color: const Color(0xFF69F0AE),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToolInputRow(
            controller: _controller,
            hint: '192.168.1.10/24',
            buttonLabel: 'محاسبه',
            busy: false,
            onRun: _calculate,
            keyboardType: TextInputType.text,
          ),
          if (_error != null) ToolError(_error!),
          if (info != null) ...[
            const SizedBox(height: 10),
            CopyableRow(
              label: 'آدرس شبکه',
              value: '${info.network}/${info.prefix}',
            ),
            CopyableRow(label: 'ماسک', value: info.netmask),
            CopyableRow(label: 'برادکست', value: info.broadcast),
            CopyableRow(label: 'اولین هاست', value: info.firstHost),
            CopyableRow(label: 'آخرین هاست', value: info.lastHost),
            CopyableRow(
              label: 'هاست قابل استفاده',
              value: '${info.usableHosts} از ${info.totalAddresses}',
              color: kCyan,
            ),
          ],
        ],
      ),
    );
  }
}
