import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/filename_normalizer.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class YoutubeDownloadScreen extends StatefulWidget {
  const YoutubeDownloadScreen({super.key});

  @override
  State<YoutubeDownloadScreen> createState() => _YoutubeDownloadScreenState();
}

class _YoutubeDownloadScreenState extends State<YoutubeDownloadScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  static const List<String> _quickGenres = [
    'Lofi Chill',
    'V-Pop Acoustic',
    'Jazz Piano',
    'Nhạc Trịnh',
    'Synthwave',
    'EDM Remix',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    _searchCtrl.text = query;
    FocusScope.of(context).unfocus();
    await context.read<SpeakerController>().searchYoutube(query);
  }

  Future<void> _startYoutubeUpload(YoutubeTrackResult track) async {
    final controller = context.read<SpeakerController>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await controller.downloadAndUploadYoutubeTrack(track);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã tải "${FilenameNormalizer.normalizeForSd(track.title)}" lên thẻ SD của loa!'
              : (controller.uploadTask.errorMessage ??
                  'Không thể tải bài hát từ YouTube.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final task = controller.uploadTask;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm nhạc YouTube & Tải lên loa'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _performSearch,
                  decoration: InputDecoration(
                    hintText: 'Nhập tên bài hát, ca sĩ trên YouTube...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.clear_rounded),
                          ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: controller.isSearchingYoutube
                    ? null
                    : () => _performSearch(_searchCtrl.text),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: controller.isSearchingYoutube
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Tìm'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _quickGenres.map((genre) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(genre),
                    backgroundColor: AppColors.bgSurface,
                    side: const BorderSide(color: AppColors.border),
                    onPressed: () => _performSearch(genre),
                  ),
                );
              }).toList(),
            ),
          ),
          if (controller.youtubeNote != null) ...[
            const SizedBox(height: 10),
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AppColors.primaryBright),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.youtubeNote!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (task.isFromYoutube && task.stage != UploadStage.idle) ...[
            const SizedBox(height: 14),
            _YoutubeTransferCard(
              task: task,
              onCancel: controller.cancelUpload,
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Kết quả tìm kiếm YouTube',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (controller.isSearchingYoutube && controller.youtubeResults.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller.youtubeResults.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Nhập từ khóa để tìm nhạc trên YouTube.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ...controller.youtubeResults.map((track) {
              final normalized = FilenameNormalizer.normalizeForSd(track.title);
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 96,
                            height: 60,
                            child: Image.network(
                              track.thumbnailUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: AppColors.bgCard,
                                child: const Icon(
                                  Icons.ondemand_video_rounded,
                                  color: AppColors.danger,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${track.author} • ${track.durationLabel} • ~${track.estimatedSizeMb} MB',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SD: $normalized',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.wifiGreen,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: task.isActive
                              ? null
                              : () => _startYoutubeUpload(track),
                          icon: const Icon(Icons.download_for_offline_rounded,
                              size: 18),
                          label: const Text('Tải lên loa'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _YoutubeTransferCard extends StatelessWidget {
  const _YoutubeTransferCard({
    required this.task,
    required this.onCancel,
  });

  final UploadTaskState task;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      backgroundColor: AppColors.bgCard,
      borderColor: AppColors.primary.alphaPct(0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sync_rounded,
                  color: AppColors.primaryBright, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.normalizedName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (task.isActive)
                TextButton(
                  onPressed: onCancel,
                  child: const Text(
                    'Hủy',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _StageRow(
            label: '1. Tải luồng âm thanh từ YouTube',
            done: task.stage.index > UploadStage.fetchingYoutube.index,
            active: task.stage == UploadStage.fetchingYoutube,
          ),
          _StageRow(
            label: '2. Đóng gói chuẩn MP3 & bỏ dấu tên tệp',
            done: task.stage.index > UploadStage.convertingMp3.index,
            active: task.stage == UploadStage.convertingMp3,
          ),
          _StageRow(
            label: '3. Ghi từng gói 4 KB lên thẻ SD ESP32-C3',
            done: task.stage == UploadStage.completed,
            active: task.stage == UploadStage.uploadingToEsp,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: task.progress,
              minHeight: 6,
              backgroundColor: AppColors.border,
              color: task.stage == UploadStage.failed
                  ? AppColors.danger
                  : task.stage == UploadStage.completed
                      ? AppColors.wifiGreen
                      : AppColors.primaryBright,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            task.stage == UploadStage.failed
                ? (task.errorMessage ?? 'Thất bại')
                : '${task.stage.label} (${(task.progress * 100).round()}%${task.speedKbps > 0 ? ' • ${task.speedKbps.toStringAsFixed(0)} KB/s' : ''})',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.done,
    required this.active,
  });

  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = done
        ? AppColors.wifiGreen
        : active
            ? AppColors.primaryBright
            : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : active
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: done || active
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
