import 'package:esp32_audio_app/screens/connection_qr_screen.dart';
import 'package:esp32_audio_app/screens/player_screen.dart';
import 'package:esp32_audio_app/screens/radio_screen.dart';
import 'package:esp32_audio_app/screens/sd_library_screen.dart';
import 'package:esp32_audio_app/screens/youtube_download_screen.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/widgets/lock_screen_popup_preview.dart';
import 'package:esp32_audio_app/widgets/mini_player_bar.dart';
import 'package:esp32_audio_app/widgets/tft_display_preview.dart';
import 'package:esp32_audio_app/widgets/upload_progress_banner.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedTab = 0;

  static const List<_NavItemData> _navItems = [
    _NavItemData(
      label: 'Phát nhạc',
      icon: Icons.speaker_outlined,
      selectedIcon: Icons.speaker_rounded,
    ),
    _NavItemData(
      label: 'Thẻ SD',
      icon: Icons.sd_card_outlined,
      selectedIcon: Icons.sd_card_rounded,
    ),
    _NavItemData(
      label: 'Radio',
      icon: Icons.radio_outlined,
      selectedIcon: Icons.radio_rounded,
    ),
    _NavItemData(
      label: 'YouTube',
      icon: Icons.ondemand_video_outlined,
      selectedIcon: Icons.ondemand_video_rounded,
    ),
    _NavItemData(
      label: 'Kết nối',
      icon: Icons.qr_code_2_outlined,
      selectedIcon: Icons.qr_code_2_rounded,
    ),
  ];

  void _goToTab(int index) {
    setState(() => _selectedTab = index.clamp(0, _navItems.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 840;

    final pages = <Widget>[
      const PlayerScreen(),
      const SdLibraryScreen(),
      const RadioScreen(),
      const YoutubeDownloadScreen(),
      const ConnectionQrScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: Column(
        children: [
          // Single-line compact top header (Desktop nav + Mobile brand header)
          Container(
            color: AppColors.bgCanvas,
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: SizedBox(
                    height: 60,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          const Text(
                            'ESP32 Audio',
                            style: AppType.brandWordmark,
                          ),
                          if (isDesktop) ...[
                            const SizedBox(width: 36),
                            Expanded(
                              child: Row(
                                children: List.generate(_navItems.length, (i) {
                                  final active = i == _selectedTab;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 22),
                                    child: InkWell(
                                      onTap: () => _goToTab(i),
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                          horizontal: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: active
                                                  ? AppColors.accent
                                                  : Colors.transparent,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          _navItems[i].label,
                                          style: (active
                                                  ? AppType.bodyStrong
                                                  : AppType.body)
                                              .copyWith(
                                            color: active
                                                ? AppColors.inkPrimary
                                                : AppColors.inkMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            Text(
                              s.isDemoMode
                                  ? 'Demo · ${s.espIp}'
                                  : 'ESP32 · ${s.espIp}',
                              style: AppType.tabular(AppType.small),
                            ),
                            const SizedBox(width: 8),
                          ] else ...[
                            const Spacer(),
                            Text(
                              s.wifiConnected ? s.wifiSsid : 'Offline',
                              style: AppType.small,
                            ),
                            const SizedBox(width: 4),
                          ],
                          IconButton(
                            tooltip: 'Mô phỏng màn hình TFT 240×240',
                            onPressed: () => TftDisplayPreview.show(context),
                            icon: const Icon(
                              Icons.smart_display_outlined,
                              color: AppColors.inkPrimary,
                              size: 21,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Xem Pop-up màn hình khóa',
                            onPressed: () =>
                                LockScreenPopupPreview.show(context),
                            icon: const Icon(
                              Icons.phonelink_lock_rounded,
                              color: AppColors.inkPrimary,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.hairline),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: const UploadProgressBanner(),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: IndexedStack(
                  index: _selectedTab,
                  children: pages,
                ),
              ),
            ),
          ),
          if (_selectedTab != 0)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: MiniPlayerBar(
                  onTapExpand: () => _goToTab(0),
                ),
              ),
            ),
          if (!isDesktop)
            _MobileBottomBar(
              items: _navItems,
              selectedIndex: _selectedTab,
              onSelect: _goToTab,
            ),
        ],
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<_NavItemData> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgSurface,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == selectedIndex;
              final color = selected ? AppColors.accent : AppColors.inkMuted;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selected ? item.selectedIcon : item.icon,
                        color: color,
                        size: 22,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.small.copyWith(
                          color: color,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
