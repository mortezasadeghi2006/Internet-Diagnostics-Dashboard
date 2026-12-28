import 'package:flutter/material.dart';

import '../widgets/entrance_animation.dart';
import '../widgets/tools/dns_tool.dart';
import '../widgets/tools/http_inspector_tool.dart';
import '../widgets/tools/ip_details_tool.dart';
import '../widgets/tools/port_checker_tool.dart';
import '../widgets/tools/subnet_tool.dart';
import '../widgets/tools/tcp_ping_tool.dart';

/// بخش چهارم برنامه: جعبه‌ابزار شبکه.
/// هر ابزار در فایل جدا زیر widgets/tools/ است تا ماژولار بماند.
class NetworkToolsScreen extends StatelessWidget {
  const NetworkToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const tools = <Widget>[
      IpDetailsTool(),
      DnsTool(),
      TcpPingTool(),
      PortCheckerTool(),
      HttpInspectorTool(),
      SubnetTool(),
    ];
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: tools.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        if (index == tools.length) return const SizedBox(height: 10);
        return EntranceAnimation(index: index, child: tools[index]);
      },
    );
  }
}
