import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/filename_normalizer.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class UploadMusicSheet extends StatefulWidget {
  const UploadMusicSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const UploadMusicSheet(),
    );
  }

  @override
  State<UploadMusicSheet> createState() => _UploadMusicSheetState();
}

class _UploadMusicSheetState extends State<UploadMusicSheet> {
  String? _selectedName;
  int _selectedSize = 0;
  Stream<List<int>>? _selectedStream;
  String? _validationError;

  Future<void> _pickLocalFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'wav'],
        withReadStream: true,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      if (!FilenameNormalizer.isSupportedAudioExtension(file.name)) {
        setState(() {
          _validationError = 'Chỉ hỗ trợ tệp .mp3 hoặc .wav.';
        });
        return;
      }

      setState(() {
        _selectedName = file.name;
        _selectedSize = file.size;
        _selectedStream = file.readStream;
        _validationError = null;
      });
    } catch (e) {
      setState(() {
        _validationError = 'Không thể mở trình chọn tệp: $e';
      });
    }
  }

  void _pickDemoFile() {
    setState(() {
      _selectedName = 'Em Của Ngày Hôm Qua (Acoustic Cover).mp3';
      _selectedSize = 4250000;
      _selectedStream = null;
      _validationError = null;
    });
  }

  Future<void> _startUpload() async {
    if (_selectedName == null) return;
    final controller = context.read<SpeakerController>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();

    final ok = await controller.uploadLocalFile(
      originalName: _selectedName!,
      sizeBytes: _selectedSize,
      byteStream: _selectedStream,
    );

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã tải "${FilenameNormalizer.normalizeForSd(_selectedName!)}" lên thẻ SD của loa!'
              : (controller.uploadTask.errorMessage ?? 'Tải tệp thất bại.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final isSdPlaying = controller.state.source == AudioSourceMode.sd &&
        controller.state.status == PlaybackStatus.playing;
    final normalized = _selectedName == null
        ? null
        : FilenameNormalizer.normalizeForSd(_selectedName!);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Tải nhạc lên thẻ SD của loa',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Hỗ trợ định dạng MP3 và WAV. Tên tệp tiếng Việt sẽ tự động bỏ dấu để hiển thị chuẩn trên màn hình ST7789.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (isSdPlaying)
            AppSurfaceCard(
              backgroundColor: AppColors.warning.alphaPct(0.12),
              borderColor: AppColors.warning.alphaPct(0.45),
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: AppColors.warning, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Phát nhạc từ thẻ SD sẽ tự động tạm dừng trong lúc ghi tệp để tránh tranh chấp bus SPI trên ESP32-C3.',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickLocalFile,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: const Text('Chọn file từ máy'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBright,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _pickDemoFile,
                icon: const Icon(Icons.science_outlined, size: 18),
                label: const Text('File mẫu'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 10),
            Text(
              _validationError!,
              style: const TextStyle(color: AppColors.danger, fontSize: 13),
            ),
          ],
          if (_selectedName != null) ...[
            const SizedBox(height: 14),
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.audio_file_rounded,
                          color: AppColors.primaryBright),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        FilenameNormalizer.formatBytes(_selectedSize),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tên lưu trên thẻ SD: $normalized',
                    style: const TextStyle(
                      color: AppColors.wifiGreen,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _selectedName == null ? null : _startUpload,
              icon: const Icon(Icons.cloud_upload_rounded),
              label: const Text('Bắt đầu tải lên ESP32-C3 (gói 4 KB)'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.border,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
