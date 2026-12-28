import 'package:flutter/material.dart';

import '../../constants.dart';
import '../../services/ip_info_service.dart';
import 'tool_shell.dart';

/// جزئیات آی‌پی عمومی فعلی از Cloudflare trace.
class IpDetailsTool extends StatefulWidget {
  const IpDetailsTool({super.key});

  @override
  State<IpDetailsTool> createState() => _IpDetailsToolState();
}

class _IpDetailsToolState extends State<IpDetailsTool> {
  final _service = IpInfoService();
  bool _busy = false;
  IpInfo? _info;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await _service.fetch();
      if (!mounted) return;
      setState(() => _info = info);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'دریافت اطلاعات آی‌پی ممکن نشد.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return ToolShell(
      title: 'جزئیات آی‌پی من',
      icon: Icons.public_rounded,
      color: kPink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_busy && info == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: kPink,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'در حال دریافت...',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (_error != null) ToolError(_error!),
          if (info != null) ...[
            CopyableRow(label: 'آی‌پی عمومی', value: info.ip, color: kCyan),
            CopyableRow(label: 'کشور', value: info.countryLabel),
            if (info.colo != null)
              CopyableRow(label: 'دیتاسنتر Cloudflare', value: info.colo!),
            if (info.tlsVersion != null)
              CopyableRow(label: 'نسخه TLS', value: info.tlsVersion!),
            if (info.httpVersion != null)
              CopyableRow(label: 'نسخه HTTP', value: info.httpVersion!),
            CopyableRow(
              label: 'وضعیت',
              value: info.isIran
                  ? 'اینترنت ایران'
                  : 'خارج از ایران / فیلترشکن فعال',
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('به‌روزرسانی'),
            ),
          ),
        ],
      ),
    );
  }
}
