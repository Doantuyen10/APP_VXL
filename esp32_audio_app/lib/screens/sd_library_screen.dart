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
        title: const Text('Xóa bài hát khỏi thẻ SD?'),
        content: Text(
          'Tệp "${track.fileName}" sẽ bị xóa khỏi thẻ MicroSD trên loa ESP32-C3.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Xóa'),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thư viện thẻ MicroSD'),
        actions: [
          IconButton(
            tooltip: 'Quét lại danh sách bài',
            onPressed: controller.rescanSd,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => UploadMusicSheet.show(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.upload_file_rounded),
        label: const Text('Tải nhạc lên loa'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          AppSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sd_storage_rounded,
                        color: AppColors.wifiGreen),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Thẻ MicroSD FAT32',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${s.sdUsedMb.toStringAsFixed(1)} MB / ${(s.sdTotalMb / 1024).toStringAsFixed(1)} GB',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: usedRatio,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    color: AppColors.wifiGreen,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${controller.tracks.length} tệp nhạc sẵn sàng phát qua SPI2',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: const InputDecoration(
              hintText: 'Tìm bài hát trên thẻ SD...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          if (filteredTracks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Không có bài hát nào phù hợp.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ...filteredTracks.map((track) {
              final isCurrent = s.source == AudioSourceMode.sd &&
                  s.currentTrackId == track.id;
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                backgroundColor:
                    isCurrent ? AppColors.bgCard : AppColors.bgSurface,
                borderColor: isCurrent
                    ? AppColors.wifiGreen.alphaPct(0.65)
                    : AppColors.border,
                onTap: () => controller.selectTrack(track),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (isCurrent
                                ? AppColors.wifiGreen
                                : AppColors.primary)
                            .alphaPct(0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isCurrent
                            ? Icons.equalizer_rounded
                            : Icons.music_note_rounded,
                        color: isCurrent
                            ? AppColors.wifiGreen
                            : AppColors.primaryBright,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? AppColors.wifiGreen
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.bgDeep,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  track.format,
                                  style: const TextStyle(
                                    color: AppColors.primaryBright,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${FilenameNormalizer.formatBytes(track.sizeBytes)} • ${track.fileName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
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
                        color: AppColors.textSecondary,
                      ),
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
