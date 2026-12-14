import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class UploadProgressBanner extends StatelessWidget {
  const UploadProgressBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final task = controller.uploadTask;

    if (task.stage == UploadStage.idle) {
      return const SizedBox.shrink();
    }

    final isFailed = task.stage == UploadStage.failed;
    final isDone = task.stage == UploadStage.completed;
    final accent = isFailed
        ? AppColors.danger
        : isDone
            ? AppColors.wifiGreen
            : AppColors.primaryBright;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.alphaPct(0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                isFailed
                    ? Icons.error_outline_rounded
                    : isDone
                        ? Icons.check_circle_rounded
                        : task.isFromYoutube
                            ? Icons.ondemand_video_rounded
                            : Icons.upload_rounded,
                color: accent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.normalizedName.isNotEmpty
                      ? task.normalizedName
                      : task.originalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (task.isActive)
                TextButton(
                  onPressed: controller.cancelUpload,
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Hủy',
                    style: TextStyle(color: AppColors.danger, fontSize: 12),
                  ),
                )
              else
                InkWell(
                  onTap: controller.clearUploadBanner,
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  isFailed ? (task.errorMessage ?? task.stage.label) : task.stage.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ),
              if (task.speedKbps > 0 && task.isActive)
                Text(
                  '${task.speedKbps.toStringAsFixed(0)} KB/s • ${(task.progress * 100).round()}%',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (task.isActive) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: task.progress,
                minHeight: 4,
                backgroundColor: AppColors.border,
                color: accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
