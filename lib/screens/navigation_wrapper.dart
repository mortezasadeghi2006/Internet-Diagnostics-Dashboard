import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

import '../constants.dart';
import '../widgets/neu_card.dart';
import 'site_test_screen.dart';
import 'speed_test_screen.dart';

class NavigationWrapper extends StatefulWidget {
  const NavigationWrapper({super.key});

  @override
  State<NavigationWrapper> createState() => _NavigationWrapperState();
}

class _NavigationWrapperState extends State<NavigationWrapper> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedPageIndex = 0;

  String _ip = 'در حال دریافت...';
  String _country = '...';
  String _countryCode = 'IR';
  bool _isIranIp = true;

  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    _fetchIpInfo();
  }

  @override
  void dispose() {
    _httpClient.close(force: true);
    super.dispose();
  }

  Future<void> _fetchIpInfo() async {
    try {
      final req = await _httpClient.getUrl(Uri.parse('$kCloudflareHost/cdn-cgi/trace'));
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final text = await res.transform(utf8.decoder).join();
        final map = <String, String>{};
        for (final line in text.trim().split('\n')) {
          final parts = line.split('=');
          if (parts.length == 2) {
            map[parts[0]] = parts[1];
          }
        }

        final code = map['loc'] ?? 'IR';
        final flag = _getCountryFlag(code);
        setState(() {
          _ip = map['ip'] ?? '-';
          _countryCode = code;
          _country = '$flag $code';
          _isIranIp = (code.toUpperCase() == 'IR');
        });
      }
    } catch (_) {
      setState(() {
        _ip = 'نامشخص';
        _country = 'در دسترس نیست';
      });
    }
  }

  String _getCountryFlag(String code) {
    if (code.length != 2) return '🌐';
    return String.fromCharCodes(
      code.toUpperCase().codeUnits.map((c) => c + 127397),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      SpeedTestScreen(
        ip: _ip,
        country: _country,
        onRefreshIp: _fetchIpInfo,
      ),
      SiteTestScreen(
        ip: _ip,
        country: _country,
        countryCode: _countryCode,
        isIranIp: _isIranIp,
      ),
    ];

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0F19),
        elevation: 0,
        centerTitle: true,
        title: Text(
          _selectedPageIndex == 0 ? 'سنجش سرعت اینترنت' : 'تست دسترسی سایت‌ها',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF141C2E),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 8,
                  offset: const Offset(2, 4),
                ),
              ],
            ),
            child: const Icon(Icons.menu_rounded, color: Color(0xFF00F2FE), size: 22),
          ),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      ),
      drawer: Drawer(
        backgroundColor: const Color(0xFF0F172A),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF00F2FE), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F2FE).withOpacity(0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'icon/Gemini_Generated_Image.jpeg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    kAppTitle,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Internet Diagnostics Dashboard',
                    style: TextStyle(
                      color: Color(0xFF00F2FE),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'آی‌پی شما: $_ip ($_country)',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 12),
            _buildDrawerTile(
              index: 0,
              icon: Icons.speed_rounded,
              title: 'صفحه اصلی (تست سرعت)',
              subtitle: 'سنجش پینگ، جیتر، دانلود و آپلود',
            ),
            _buildDrawerTile(
              index: 1,
              icon: Icons.language_rounded,
              title: 'تست دسترسی و پینگ سایت‌ها',
              subtitle: 'اپ هایی که باید با اینترنت ایران باز بشن',
            ),
          ],
        ),
      ),
      body: pages[_selectedPageIndex],
    );
  }

  Widget _buildDrawerTile({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedPageIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: NeuCard(
        borderRadius: 14,
        color: isSelected ? const Color(0xFF1E293B) : const Color(0xFF141C2E),
        glowColor: isSelected ? const Color(0xFF00F2FE) : null,
        onTap: () {
          setState(() {
            _selectedPageIndex = index;
          });
          Navigator.of(context).pop();
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF00F2FE).withOpacity(0.15)
                    : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected ? const Color(0xFF00F2FE) : Colors.white70,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: isSelected ? Colors.cyan.shade200 : Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
