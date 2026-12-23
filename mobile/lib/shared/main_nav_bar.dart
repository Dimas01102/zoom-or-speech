import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/scan/pages/camera_permission_page.dart';
import 'login_required_dialog.dart';
import 'tutorial_keys.dart';

/// Tab aktif di MainShell
class MainTabNotifier extends Notifier<int> {
  @override
  int build() {
    // Ganti akun / keluar -> kembali ke Beranda, supaya Tamu tidak mewarisi
    // tab (mis. Riwayat) milik akun sebelumnya.
    ref.watch(authStateProvider.select((a) => a.value?.uid));
    return 0;
  }

  void select(int index) => state = index;
}

final mainTabProvider =
    NotifierProvider<MainTabNotifier, int>(MainTabNotifier.new);

/// Pilih tab di MainShell. Return false kalau ditolak (tamu buka Riwayat).
bool selectMainTab(BuildContext context, WidgetRef ref, int index) {
  if (index == 1) {
    final user = ref.read(authStateProvider).value;
    if (user != null && user.isAnonymous) {
      showLoginRequiredDialog(context, ref.read(appStringsProvider).notLoggedIn);
      return false;
    }
  }
  ref.read(mainTabProvider.notifier).select(index);
  return true;
}

/// Tombol kamera bulat di tengah bottom bar.
/// [useTourKey] hanya true di MainShell, karena GlobalKey tidak boleh
/// dipakai dua widget sekaligus.
class MainScanFab extends StatelessWidget {
  const MainScanFab({super.key, this.useTourKey = false});

  final bool useTourKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: useTourKey ? TutorialKeys.scanFab : null,
      height: 64,
      width: 64,
      child: FloatingActionButton(
        heroTag: useTourKey ? 'main_scan_fab' : 'detail_scan_fab',
        elevation: 4,
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CameraPermissionPage()),
        ),
        child: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
      ),
    );
  }
}

/// Bottom bar utama (Beranda, Riwayat, [kamera], Tutorial, Pengaturan).
/// Dipakai di MainShell dan halaman detail tutorial.
class MainBottomBar extends ConsumerWidget {
  const MainBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.useTourKeys = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool useTourKeys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(appStringsProvider);

    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: Colors.white,
      height: 64,
      padding: EdgeInsets.zero,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon: Icons.home_outlined,
            label: t.navHome,
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          _NavItem(
            key: useTourKeys ? TutorialKeys.navHistory : null,
            icon: Icons.history,
            label: t.navHistory,
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(width: 40),
          _NavItem(
            key: useTourKeys ? TutorialKeys.navTutorial : null,
            icon: Icons.menu_book_outlined,
            label: t.tutorial,
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          _NavItem(
            key: useTourKeys ? TutorialKeys.navSettings : null,
            icon: Icons.settings_outlined,
            label: t.navSettings,
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: color, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}