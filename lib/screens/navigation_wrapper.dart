import 'package:flutter/material.dart';

import '../constants.dart';
import '../services/ip_info_service.dart';
import '../widgets/neu_card.dart';
import 'download_manager_screen.dart';
import 'network_tools_screen.dart';
import 'site_test_screen.dart';
import 'speed_test_screen.dart';

class _PageDef {
  final String title;
  final String drawerTitle;
  final String subtitle;
  final IconData icon;
  const _PageDef(this.title, this.drawerTitle, this.subtitle, this.icon);
}

const List<_PageDef> _pages = [
  _PageDef(
    'سنجش سرعت اینترنت',
    'صفحه اصلی (تست سرعت)',
    'سنجش پینگ، جیتر، دانلود و آپلود',
    Icons.speed_rounded,
  ),
  _PageDef(
    'تست دسترسی سایت‌ها',
    'تست دسترسی و پینگ سایت‌ها',
    'اپ هایی که باید با اینترنت ایران باز بشن',
    Icons.language_rounded,
  ),
  _PageDef(
    'دانلود منیجر و تایمر',
    'دانلود منیجر (زمان‌بندی دار)',
    'دانلود از لینک مستقیم با تایمر و ادامه دانلود',
    Icons.download_for_offline_rounded,
  ),
  _PageDef(
    'ابزارهای شبکه',
    'ابزارهای شبکه',
    'DNS، پینگ TCP، پورت، هدر HTTP و زیرشبکه',
    Icons.handyman_rounded,
  ),
];

class NavigationWrapper extends StatefulWidget {
  const NavigationWrapper({super.key});

  @override
  State<NavigationWrapper> createState() => _NavigationWrapperState();
}

class _NavigationWrapperState extends State<NavigationWrapper> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _ipService = IpInfoService();
  int _selectedPageIndex = 0;

  String _ip = 'در حال دریافت...';
  String _country = '...';
  String _countryCode = 'IR';
  bool _isIranIp = true;
  bool _ipKnown = false;
  bool _ipLoading = true;
  bool _ipError = false;

  @override
  void initState() {
    super.initState();
    _fetchIpInfo();
  }

  Future<void> _fetchIpInfo() async {
    if (mounted) {
      setState(() {
        _ipLoading = true;
        _ipError = false;
      });
    }
    try {
      final info = await _ipService.fetch();
      if (!mounted) return;
      setState(() {
        _ip = info.ip;
        _countryCode = info.countryCode;
        _country = info.countryLabel;
        _isIranIp = info.isIran;
        _ipKnown = true;
        _ipLoading = false;
        _ipError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (!_ipKnown) {
          _ip = 'نامشخص';
          _country = 'در دسترس نیست';
        }
        _ipLoading = false;
        _ipError = true;
      });
    }
  }

  void _selectPage(int index) {
    setState(() => _selectedPageIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      SpeedTestScreen(
        ip: _ip,
        country: _country,
        ipLoading: _ipLoading,
        ipError: _ipError,
        onRefreshIp: _fetchIpInfo,
      ),
      SiteTestScreen(
        ip: _ip,
        country: _country,
        countryCode: _countryCode,
        isIranIp: _isIranIp,
        ipKnown: _ipKnown,
      ),
      const DownloadManagerScreen(),
      const NetworkToolsScreen(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Text(
            _pages[_selectedPageIndex].title,
            key: ValueKey(_selectedPageIndex),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: kCardColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 8,
                  offset: const Offset(2, 4),
                ),
              ],
            ),
            child: const Icon(Icons.menu_rounded, color: kCyan, size: 22),
          ),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      ),
      drawer: _buildDrawer(),
      // همه صفحه‌ها زنده می‌مانند تا با عوض کردن تب، دانلودها و تایمرها
      // لغو نشوند؛ جابه‌جایی با محو ملایم انجام می‌شود.
      body: Stack(
        children: [
          for (var i = 0; i < pages.length; i++)
            IgnorePointer(
              ignoring: i != _selectedPageIndex,
              child: AnimatedOpacity(
                opacity: i == _selectedPageIndex ? 1 : 0,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
                child: TickerMode(
                  enabled: i == _selectedPageIndex,
                  child: pages[i],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedPageIndex,
        onDestinationSelected: _selectPage,
        destinations: [
          for (final page in _pages)
            NavigationDestination(
              icon: Icon(page.icon),
              selectedIcon: Icon(page.icon, color: kCyan),
              label: page.title.split(' ').first == 'سنجش'
                  ? 'تست سرعت'
                  : page.title.split(' ').first == 'تست'
                  ? 'سایت‌ها'
                  : page.title.split(' ').first == 'دانلود'
                  ? 'دانلود'
                  : 'ابزارها',
            ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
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
                    border: Border.all(color: kCyan, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: kCyan.withValues(alpha: 0.4),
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
                      // اگر فایل آیکن در پروژه نبود، به‌جای صفحه قرمز
                      // یک جایگزین گرادیانی با آیکن نمایش داده می‌شود.
                      errorBuilder: (context, error, stackTrace) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [kCyan, Color(0xFF7F00FF)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                        ),
                        child: const Icon(
                          Icons.speed_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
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
                    color: kCyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'آی‌پی شما: $_ip ($_country)',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Text(
              'بخش‌های اصلی',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          for (var i = 0; i < 3; i++) _buildDrawerTile(i),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              'ابزارها',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          _buildDrawerTile(3),
          const SizedBox(height: 16),
          const Divider(color: Colors.white10),
          ListTile(
            leading: const Icon(
              Icons.info_outline_rounded,
              color: Colors.white54,
            ),
            title: const Text(
              'درباره برنامه',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            subtitle: const Text(
              'نسخه $kAppVersion — جعبه‌ابزار تشخیص اینترنت',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            onTap: () {
              Navigator.of(context).pop();
              showAboutDialog(
                context: context,
                applicationName: kAppTitle,
                applicationVersion: kAppVersion,
                applicationLegalese:
                    'تست سرعت، تست دسترسی سایت‌ها، دانلود منیجر و ابزارهای شبکه.\n'
                    'سنجش سرعت با روش پنجره‌ای دقیق و سرورهای Ookla و Cloudflare انجام می‌شود.',
              );
            },
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildDrawerTile(int index) {
    final page = _pages[index];
    final isSelected = _selectedPageIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: NeuCard(
        borderRadius: 14,
        color: isSelected ? const Color(0xFF1E293B) : kCardColor,
        glowColor: isSelected ? kCyan : null,
        onTap: () {
          _selectPage(index);
          Navigator.of(context).pop();
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? kCyan.withValues(alpha: 0.15)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                page.icon,
                color: isSelected ? kCyan : Colors.white70,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    page.drawerTitle,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    page.subtitle,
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
