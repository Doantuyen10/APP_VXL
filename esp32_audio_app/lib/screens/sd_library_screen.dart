import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/filename_normalizer.dart';
import 'package:esp32_audio_app/widgets/upload_music_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class SdLibraryScreen extends StatefulWidget {
  const SdLibraryScreen({super.key});

  @override
  State<SdLibraryScreen> createState() => _SdLibraryScreenState();
}

class _SdLibraryScreenState extends State<SdLibraryScreen> {
  String _searchQuery = '';

  Future<void> _confirmDelete(
    BuildContext context,
    SpeakerController controller,
    TrackItem track,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: const Text('Xóa bài hát khỏi thẻ SD', style: AppType.heading),
        content: Text(
          'Tệp "${track.fileName}" sẽ bị xóa khỏi thẻ MicroSD trên loa ESP32-C3.',
          style: AppType.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.semanticDanger,
            ),
            child: const Text('Xóa tệp'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteTrack(track);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final usedRatio =
        s.sdTotalMb > 0 ? (s.sdUsedMb / s.sdTotalMb).clamp(0.0, 1.0) : 0.0;

    final filteredTracks = controller.tracks.where((track) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return track.title.toLowerCase().contains(q) ||
          track.fileName.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: [
        // Direct section heading + Single primary action
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text('Thẻ nhớ MicroSD', style: AppType.heading),
            ),
            IconButton(
              tooltip: 'Quét lại danh sách bài',
              onPressed: controller.rescanSd,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.inkMuted),
            ),
            const SizedBox(width: 4),
            FilledButton.icon(
              onPressed: () => UploadMusicSheet.show(context),
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Tải nhạc lên loa'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '${controller.tracks.length} tệp nhạc sẵn sàng qua SPI2',
              style: AppType.tabular(AppType.small),
            ),
            const Spacer(),
            Text(
              '${s.sdUsedMb.toStringAsFixed(1)} MB / ${(s.sdTotalMb / 1024).toStringAsFixed(1)} GB',
              style: AppType.tabular(AppType.small),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: usedRatio,
            minHeight: 3,
            backgroundColor: AppColors.hairline,
            color: AppColors.inkPrimary,
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          onChanged: (v) => setState(() => _searchQuery = v),
          style: AppType.body,
          decoration: const InputDecoration(
            hintText: 'Tìm bài hát hoặc tên tệp trên thẻ SD...',
            prefixIcon: Icon(Icons.search_rounded, color: AppColors.inkMuted),
          ),
        ),
        const SizedBox(height: 16),
        if (filteredTracks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                'Không có bài hát nào phù hợp.',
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
              children: List.generate(filteredTracks.length, (index) {
                final track = filteredTracks[index];
                final isCurrent = s.source == AudioSourceMode.sd &&
                    s.currentTrackId == track.id;
                return Column(
                  children: [
                    if (index > 0)
                      const Divider(height: 1, color: AppColors.hairline),
                    InkWell(
                      onTap: () => controller.selectTrack(track),
                      borderRadius: BorderRadius.vertical(
                        top: index == 0
                            ? const Radius.circular(12)
                            : Radius.zero,
                        bottom: index == filteredTracks.length - 1
                            ? const Radius.circular(12)
                            : Radius.zero,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 3,
                              height: 36,
                              margin: const EdgeInsets.only(right: 14),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? AppColors.accent
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.bodyStrong.copyWith(
                                      color: isCurrent
                                          ? AppColors.accent
                                          : AppColors.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${track.format} · ${track.durationLabel} · ${FilenameNormalizer.formatBytes(track.sizeBytes)} · ${track.fileName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.tabular(AppType.small),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Xóa bài hát',
                              onPressed: () =>
                                  _confirmDelete(context, controller, track),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.inkMuted,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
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
