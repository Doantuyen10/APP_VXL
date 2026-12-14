import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Interactive simulation of the OS Lock-Screen Media Notification Pop-up
/// shown when the phone screen is turned off while the ESP32-C3 speaker plays.
class LockScreenPopupPreview extends StatelessWidget {
  const LockScreenPopupPreview({super.key});

  static Future<void> show(BuildContext context) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'LockScreenPreview',
      barrierColor: Colors.black.alphaPct(0.86),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, __) => const LockScreenPopupPreview(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;
    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: AppColors.primaryBright,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Mô phỏng màn hình khóa',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                timeStr,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 64,
                  fontWeight: FontWeight.w200,
                  letterSpacing: 2,
                ),
              ),
              const Text(
                'Màn hình điện thoại đang tắt • Loa ESP32-C3 vẫn phát',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),
              // Media Notification Pop-up Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1A2842), Color(0xFF10192C)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppColors.primary.alphaPct(0.45),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.alphaPct(0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.primary.alphaPct(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.speaker_rounded,
                            size: 14,
                            color: AppColors.primaryBright,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ESP32-C3 Audio • Điều khiển loa',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _badgeColor(s.source).alphaPct(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.source.shortBadge,
                            style: TextStyle(
                              color: _badgeColor(s.source),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: AppColors.primary.alphaPct(0.18),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.primary.alphaPct(0.4),
                            ),
                          ),
                          child: Icon(
                            s.source == AudioSourceMode.radio
                                ? Icons.radio_rounded
                                : s.source == AudioSourceMode.bluetooth
                                    ? Icons.bluetooth_audio_rounded
                                    : Icons.music_note_rounded,
                            color: AppColors.primaryBright,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                controller.currentDisplayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${controller.currentDisplaySubtitle} • Vol ${s.isMuted ? 0 : s.volume}%',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: isPlaying ? 0.62 : 0.35,
                        minHeight: 3,
                        backgroundColor: AppColors.border,
                        color: AppColors.primaryBright,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          onPressed: () => controller.stepVolume(-5),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.volume_down_rounded,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        IconButton(
                          onPressed: controller.previousItem,
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.skip_previous_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            onPressed: controller.togglePlayPause,
                            padding: EdgeInsets.zero,
                            alignment: Alignment.center,
                            icon: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: controller.nextItem,
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        IconButton(
                          onPressed: () => controller.stepVolume(5),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.volume_up_rounded,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              AppSurfaceCard(
                backgroundColor: AppColors.bgSurface.alphaPct(0.85),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      s.lockScreenPopupEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_rounded,
                      color: s.lockScreenPopupEnabled
                          ? AppColors.wifiGreen
                          : AppColors.warning,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.lockScreenPopupEnabled
                            ? 'Pop-up màn hình khóa đang BẬT qua MediaSession (audio_service). Thử bấm nút trên thẻ để điều khiển trực tiếp!'
                            : 'Pop-up màn hình khóa đang TẮT. Bạn có thể bật lại trong tab Kết nối.',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Mở khóa & Quay lại ứng dụng'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _badgeColor(AudioSourceMode mode) {
    switch (mode) {
      case AudioSourceMode.sd:
        return AppColors.wifiGreen;
      case AudioSourceMode.radio:
        return AppColors.primaryBright;
      case AudioSourceMode.bluetooth:
        return AppColors.warning;
    }
  }
}
