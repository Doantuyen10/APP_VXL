import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/screens/qr_scanner_screen.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/widgets/lock_screen_popup_preview.dart';
import 'package:esp32_audio_app/widgets/upload_music_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({
    super.key,
    required this.onNavigateTab,
  });

  final void Function(int tabIndex) onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // Top Status Header (aligned with ST7789 status bar)
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.lastSyncError != null
                            ? AppColors.danger
                            : s.isDemoMode
                                ? AppColors.warning
                                : AppColors.wifiGreen,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      s.isDemoMode
                          ? 'Demo • ${s.espIp}'
                          : 'ESP32-C3 • ${s.espIp}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Xem Pop-up khi tắt màn hình',
                onPressed: () => LockScreenPopupPreview.show(context),
                icon: const Icon(
                  Icons.phonelink_lock_rounded,
                  color: AppColors.primaryBright,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.wifiGreen.alphaPct(0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      s.wifiConnected
                          ? Icons.wifi_rounded
                          : Icons.wifi_off_rounded,
                      size: 16,
                      color: s.wifiConnected
                          ? AppColors.wifiGreen
                          : AppColors.danger,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      s.wifiConnected ? s.wifiSsid : 'Offline',
                      style: TextStyle(
                        color: s.wifiConnected
                            ? AppColors.wifiGreen
                            : AppColors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (s.lastSyncError != null) ...[
            const SizedBox(height: 10),
            AppSurfaceCard(
              backgroundColor: AppColors.danger.alphaPct(0.12),
              borderColor: AppColors.danger.alphaPct(0.45),
              padding: const EdgeInsets.all(10),
              child: Text(
                s.lastSyncError!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // 3-Mode Source Switcher (SD / Radio / Bluetooth)
          _SourceModeSelector(
            selectedMode: s.source,
            onSelect: controller.setSourceMode,
          ),
          const SizedBox(height: 18),

          // Now Playing Card (inspired by Hình 3)
          AppSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            backgroundColor: AppColors.bgSurface,
            borderColor: _modeColor(s.source).alphaPct(0.45),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _modeColor(s.source).alphaPct(0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        s.source.shortBadge,
                        style: TextStyle(
                          color: _modeColor(s.source),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Text(
                      _formatBadgeText(controller),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Animated Speaker / Disc Emblem
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _modeColor(s.source).alphaPct(isPlaying ? 0.35 : 0.16),
                        AppColors.bgCard,
                      ],
                    ),
                    border: Border.all(
                      color: _modeColor(s.source)
                          .alphaPct(isPlaying ? 0.85 : 0.35),
                      width: 2.5,
                    ),
                    boxShadow: isPlaying
                        ? [
                            BoxShadow(
                              color: _modeColor(s.source).alphaPct(0.28),
                              blurRadius: 26,
                              spreadRadius: 2,
                            ),
                          ]
                        : const [],
                  ),
                  child: Icon(
                    s.source == AudioSourceMode.radio
                        ? Icons.radio_rounded
                        : s.source == AudioSourceMode.bluetooth
                            ? Icons.bluetooth_audio_rounded
                            : Icons.album_rounded,
                    size: 52,
                    color: _modeColor(s.source),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  controller.currentDisplayTitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${s.status.displayLabel} • ${controller.currentDisplaySubtitle}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 22),

                if (s.source == AudioSourceMode.bluetooth) ...[
                  AppSurfaceCard(
                    backgroundColor: AppColors.warning.alphaPct(0.1),
                    borderColor: AppColors.warning.alphaPct(0.4),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        const Text(
                          'Chế độ Bluetooth dùng module thu A2DP ngoài qua Relay DPDT (GPIO7). Việc chọn bài và âm lượng Bluetooth được điều khiển trực tiếp từ điện thoại.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const QrScannerScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.qr_code_scanner_rounded,
                              size: 18),
                          label: const Text('Quét QR ghép đôi Bluetooth'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.warning,
                            side: const BorderSide(color: AppColors.warning),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Transport Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: controller.previousItem,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.bgCard,
                          foregroundColor: AppColors.textPrimary,
                          fixedSize: const Size(52, 52),
                          padding: EdgeInsets.zero,
                          alignment: Alignment.center,
                        ),
                        icon: const Icon(Icons.skip_previous_rounded, size: 30),
                      ),
                      const SizedBox(width: 24),
                      FilledButton(
                        onPressed: controller.togglePlayPause,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: const CircleBorder(),
                          minimumSize: const Size(74, 74),
                          fixedSize: const Size(74, 74),
                          padding: EdgeInsets.zero,
                          alignment: Alignment.center,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          elevation: 4,
                        ),
                        child: Center(
                          child: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 40,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        onPressed: controller.nextItem,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.bgCard,
                          foregroundColor: AppColors.textPrimary,
                          fixedSize: const Size(52, 52),
                          padding: EdgeInsets.zero,
                          alignment: Alignment.center,
                        ),
                        icon: const Icon(Icons.skip_next_rounded, size: 30),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Volume Control Card
          AppSurfaceCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: controller.toggleMute,
                      icon: Icon(
                        s.isMuted || s.volume == 0
                            ? Icons.volume_off_rounded
                            : s.volume < 45
                                ? Icons.volume_down_rounded
                                : Icons.volume_up_rounded,
                        color: s.isMuted
                            ? AppColors.danger
                            : AppColors.primaryBright,
                      ),
                    ),
                    const Text(
                      'Âm lượng loa MAX98357A',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      s.isMuted ? 'Tắt tiếng' : '${s.volume}%',
                      style: TextStyle(
                        color: s.isMuted
                            ? AppColors.danger
                            : AppColors.primaryBright,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Giảm 5%',
                      onPressed: () => controller.stepVolume(-5),
                      icon: const Icon(Icons.remove_circle_outline_rounded,
                          color: AppColors.textSecondary),
                    ),
                    Expanded(
                      child: Slider(
                        value: (s.isMuted ? 0 : s.volume).toDouble(),
                        min: 0,
                        max: 100,
                        divisions: 20,
                        onChanged: (v) => controller.setVolume(v.round()),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tăng 5%',
                      onPressed: () => controller.stepVolume(5),
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Quick Actions Grid
          const Text(
            'Thao tác nhanh',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.35,
            children: [
              _QuickActionTile(
                icon: Icons.cloud_upload_rounded,
                color: AppColors.primaryBright,
                title: 'Tải nhạc lên loa',
                subtitle: 'MP3 / WAV vào SD',
                onTap: () => UploadMusicSheet.show(context),
              ),
              _QuickActionTile(
                icon: Icons.ondemand_video_rounded,
                color: AppColors.danger,
                title: 'Tải từ YouTube',
                subtitle: 'Tìm & đẩy lên SD',
                onTap: () => onNavigateTab(3),
              ),
              _QuickActionTile(
                icon: Icons.add_to_queue_rounded,
                color: AppColors.wifiGreen,
                title: 'Thêm kênh Radio',
                subtitle: 'HTTP MP3 stream',
                onTap: () => onNavigateTab(2),
              ),
              _QuickActionTile(
                icon: Icons.qr_code_scanner_rounded,
                color: AppColors.warning,
                title: 'Quét QR WiFi / BT',
                subtitle: 'Kết nối nhanh',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const QrScannerScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _modeColor(AudioSourceMode mode) {
    switch (mode) {
      case AudioSourceMode.sd:
        return AppColors.wifiGreen;
      case AudioSourceMode.radio:
        return AppColors.primaryBright;
      case AudioSourceMode.bluetooth:
        return AppColors.warning;
    }
  }

  String _formatBadgeText(SpeakerController controller) {
    switch (controller.state.source) {
      case AudioSourceMode.sd:
        final t = controller.currentTrack;
        return t == null ? 'FAT32' : '${t.format} • ${t.durationLabel}';
      case AudioSourceMode.radio:
        return 'LIVE HTTP MP3';
      case AudioSourceMode.bluetooth:
        return 'GPIO7 RELAY';
    }
  }
}

class _SourceModeSelector extends StatelessWidget {
  const _SourceModeSelector({
    required this.selectedMode,
    required this.onSelect,
  });

  final AudioSourceMode selectedMode;
  final void Function(AudioSourceMode) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: AudioSourceMode.values.map((mode) {
          final isSelected = mode == selectedMode;
          final activeColor = mode == AudioSourceMode.bluetooth
              ? AppColors.warning
              : mode == AudioSourceMode.sd
                  ? AppColors.wifiGreen
                  : AppColors.primary;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(mode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? activeColor.alphaPct(0.22)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? activeColor.alphaPct(0.7)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      mode == AudioSourceMode.sd
                          ? Icons.sd_card_rounded
                          : mode == AudioSourceMode.radio
                              ? Icons.radio_rounded
                              : Icons.bluetooth_rounded,
                      size: 17,
                      color: isSelected ? activeColor : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      mode.label,
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.alphaPct(0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
