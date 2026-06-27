import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/ocr/ocr_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/trends/trends_screen.dart';
import 'theme.dart';

// ── More screen ───────────────────────────────────────────────────────────────

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('More'),
      ),
      body: ListView(
        children: [
          _MoreTile(
            icon: Icons.monitor_heart_outlined,
            label: 'ECG Analysis',
            subtitle: 'Interpret ECG reports with ACC/AHA guidelines',
            onTap: () => context.push('/ecg'),
          ),
          const Divider(height: 1, indent: 56),
          _MoreTile(
            icon: Icons.menu_book_outlined,
            label: 'Medical Glossary',
            subtitle: '85+ biomarkers and ECG terms with clinical context',
            onTap: () => context.push('/glossary'),
          ),
          const Divider(height: 1, indent: 56),
          _MoreTile(
            icon: Icons.notifications_outlined,
            label: 'Reminders',
            subtitle: 'Set up health check reminders',
            onTap: () => context.push('/reminders'),
          ),
          const Divider(height: 1, indent: 56),
          _MoreTile(
            icon: Icons.backup_outlined,
            label: 'Backup',
            subtitle: 'Export and restore your data',
            onTap: () => context.push('/backup'),
          ),
          const Divider(height: 1, indent: 56),
          _MoreTile(
            icon: Icons.settings_outlined,
            label: 'Settings',
            subtitle: 'Privacy, security, and preferences',
            onTap: () => context.push('/settings'),
          ),
          const Divider(height: 1, indent: 56),
          _MoreTile(
            icon: Icons.info_outline,
            label: 'About',
            subtitle: 'Version, licences, and support',
            onTap: () => _showAboutDialog(context),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'My Health Numbers',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: kPrimary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.favorite, color: Colors.white, size: 28),
      ),
      children: const [
        Text('Track and understand your health biomarkers privately and securely, entirely on your device.'),
      ],
    );
  }
}

class _MoreTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: kPrimary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: kPrimary, size: 22),
      ),
      title: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: kNavy,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
      ),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    );
  }
}

// ── HomeScreen shell ──────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  // Switch to a specific tab from a child widget (e.g. Dashboard → Scan)
  void _switchTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    // Build the tab bodies. Dashboard gets an onScanTap callback so the quick
    // action card can switch to the Scan tab without a route push.
    final List<Widget> tabs = [
      DashboardScreen(onScanTap: () => _switchTab(1)),
      const OcrScreen(),
      const ReportsScreen(),
      const TrendsScreen(),
      const MoreScreen(),
    ];

    return Scaffold(
      // Only the Dashboard tab renders a top AppBar at the HomeScreen level;
      // all other tabs supply their own AppBar internally.
      body: IndexedStack(
        index: _selectedIndex,
        children: tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        // Required for 5 items — without this Flutter only labels the active item
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.document_scanner_outlined),
            activeIcon: Icon(Icons.document_scanner),
            label: 'Scan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_open_outlined),
            activeIcon: Icon(Icons.folder),
            label: 'Reports',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart_outlined),
            activeIcon: Icon(Icons.show_chart),
            label: 'Trends',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.more_horiz_outlined),
            activeIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
