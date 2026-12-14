import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({
    super.key,
    required this.onTapExpand,
  });

  final VoidCallback onTapExpand;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final isPlaying = s.status == PlaybackStatus.playing;

    return GestureDetector(
      onTap: onTapExpand,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.alphaPct(0.35)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.alphaPct(0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary.alphaPct(0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                s.source == AudioSourceMode.radio
                    ? Icons.radio_rounded
                    : s.source == AudioSourceMode.bluetooth
                        ? Icons.bluetooth_audio_rounded
                        : Icons.music_note_rounded,
                color: AppColors.primaryBright,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.alphaPct(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          s.source.shortBadge,
                          style: const TextStyle(
                            color: AppColors.primaryBright,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          controller.currentDisplayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${s.status.displayLabel} • Âm lượng ${s.isMuted ? 0 : s.volume}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: controller.previousItem,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: const Icon(Icons.skip_previous_rounded,
                  color: AppColors.textPrimary),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: controller.togglePlayPause,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: Icon(
                isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                color: AppColors.primaryBright,
                size: 32,
              ),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: controller.nextItem,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: const Icon(Icons.skip_next_rounded,
                  color: AppColors.textPrimary),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
