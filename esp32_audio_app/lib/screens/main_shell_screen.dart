import 'package:esp32_audio_app/screens/connection_qr_screen.dart';
import 'package:esp32_audio_app/screens/player_screen.dart';
import 'package:esp32_audio_app/screens/radio_screen.dart';
import 'package:esp32_audio_app/screens/sd_library_screen.dart';
import 'package:esp32_audio_app/screens/youtube_download_screen.dart';
import 'package:esp32_audio_app/widgets/mini_player_bar.dart';
import 'package:esp32_audio_app/widgets/upload_progress_banner.dart';
import 'package:flutter/material.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedTab = 0;

  void _goToTab(int index) {
    setState(() => _selectedTab = index.clamp(0, 4));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PlayerScreen(onNavigateTab: _goToTab),
      const SdLibraryScreen(),
      const RadioScreen(),
      const YoutubeDownloadScreen(),
      const ConnectionQrScreen(),
    ];

    return Scaffold(
      body: Column(
        children: [
          const SafeArea(
            bottom: false,
            child: UploadProgressBanner(),
          ),
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: pages,
            ),
          ),
          if (_selectedTab != 0)
            MiniPlayerBar(
              onTapExpand: () => _goToTab(0),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: _goToTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.speaker_outlined),
            selectedIcon: Icon(Icons.speaker_rounded),
            label: 'Phát nhạc',
          ),
          NavigationDestination(
            icon: Icon(Icons.sd_card_outlined),
            selectedIcon: Icon(Icons.sd_card_rounded),
            label: 'Thẻ SD',
          ),
          NavigationDestination(
            icon: Icon(Icons.radio_outlined),
            selectedIcon: Icon(Icons.radio_rounded),
            label: 'Radio',
          ),
          NavigationDestination(
            icon: Icon(Icons.ondemand_video_outlined),
            selectedIcon: Icon(Icons.ondemand_video_rounded),
            label: 'YouTube',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_2_outlined),
            selectedIcon: Icon(Icons.qr_code_2_rounded),
            label: 'Kết nối',
          ),
        ],
      ),
    );
  }
}
