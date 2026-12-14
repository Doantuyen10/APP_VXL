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
  String _selectedGenre = 'Lofi Chill';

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
    setState(() => _selectedGenre = query);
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
              ? 'Đã tải "${FilenameNormalizer.normalizeForSd(track.title)}" lên thẻ SD của loa.'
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: [
        const Text('Tìm nhạc từ YouTube', style: AppType.heading),
        const SizedBox(height: 6),
        const Text(
          'Tìm kiếm trực tiếp và đẩy tệp âm thanh lên thẻ nhớ MicroSD trên loa ESP32-C3.',
          style: AppType.small,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                style: AppType.body,
                textInputAction: TextInputAction.search,
                onSubmitted: _performSearch,
                decoration: InputDecoration(
                  hintText: 'Nhập tên bài hát hoặc ca sĩ trên YouTube...',
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: AppColors.inkMuted),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.clear_rounded,
                              color: AppColors.inkMuted),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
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
        const SizedBox(height: 12),
        // Non-button underline text filter bar (zero chip walls)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _quickGenres.map((genre) {
              final active = _selectedGenre == genre;
              return Padding(
                padding: const EdgeInsets.only(right: 18),
                child: InkWell(
                  onTap: () => _performSearch(genre),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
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
                      genre,
                      style: (active ? AppType.smallStrong : AppType.small)
                          .copyWith(
                        color:
                            active ? AppColors.inkPrimary : AppColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (controller.youtubeNote != null) ...[
          const SizedBox(height: 12),
          Text(
            controller.youtubeNote!,
            style: AppType.small,
          ),
        ],
        if (task.isFromYoutube && task.stage != UploadStage.idle) ...[
          const SizedBox(height: 16),
          _YoutubeTransferWell(
            task: task,
            onCancel: controller.cancelUpload,
          ),
        ],
        const SizedBox(height: 18),
        if (controller.isSearchingYoutube && controller.youtubeResults.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          )
        else if (controller.youtubeResults.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Nhập từ khóa để tìm nhạc trên YouTube.',
                style: AppType.body.copyWith(color: AppColors.inkMuted),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: List.generate(controller.youtubeResults.length, (i) {
                final track = controller.youtubeResults[i];
                final normalized =
                    FilenameNormalizer.normalizeForSd(track.title);
                return Column(
                  children: [
                    if (i > 0)
                      const Divider(height: 1, color: AppColors.hairline),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 96,
                              height: 54,
                              child: Image.network(
                                track.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: AppColors.bgWell,
                                  child: const Icon(
                                    Icons.ondemand_video_rounded,
                                    color: AppColors.inkMuted,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.bodyStrong,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${track.author} · ${track.durationLabel} · ~${track.estimatedSizeMb} MB',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.tabular(AppType.small),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Tệp SD: $normalized',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.small.copyWith(
                                    color: AppColors.semanticOk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: task.isActive
                                ? null
                                : () => _startYoutubeUpload(track),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                            child: const Text('Tải lên loa'),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _YoutubeTransferWell extends StatelessWidget {
  const _YoutubeTransferWell({
    required this.task,
    required this.onCancel,
  });

  final UploadTaskState task;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isFailed = task.stage == UploadStage.failed;
    final isDone = task.stage == UploadStage.completed;
    final barColor = isFailed
        ? AppColors.semanticDanger
        : isDone
            ? AppColors.semanticOk
            : AppColors.accent;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgWell,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  task.normalizedName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong,
                ),
              ),
              if (task.isActive)
                TextButton(
                  onPressed: onCancel,
                  child: Text(
                    'Hủy',
                    style: AppType.smallStrong
                        .copyWith(color: AppColors.semanticDanger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: task.progress,
              minHeight: 4,
              backgroundColor: AppColors.hairline,
              color: barColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isFailed
                ? (task.errorMessage ?? 'Thất bại')
                : '${task.stage.label} (${(task.progress * 100).round()}%${task.speedKbps > 0 ? ' · ${task.speedKbps.toStringAsFixed(0)} KB/s' : ''})',
            style: AppType.tabular(AppType.small),
          ),
        ],
      ),
    );
  }
}
