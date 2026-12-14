import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class RadioScreen extends StatelessWidget {
  const RadioScreen({super.key});

  Future<void> _showAddStationSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _AddRadioStationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final activeStation = controller.currentStation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Radio Internet (HTTP MP3)'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddStationSheet(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm kênh Radio'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (activeStation != null)
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              borderColor: AppColors.primary.alphaPct(0.55),
              margin: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primary.alphaPct(0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.podcasts_rounded,
                      color: AppColors.primaryBright,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: s.source == AudioSourceMode.radio
                                    ? AppColors.danger.alphaPct(0.22)
                                    : AppColors.border,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                s.source == AudioSourceMode.radio
                                    ? 'ĐANG PHÁT'
                                    : 'ĐÀI ĐÃ CHỌN',
                                style: TextStyle(
                                  color: s.source == AudioSourceMode.radio
                                      ? AppColors.danger
                                      : AppColors.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                activeStation.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          activeStation.url,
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
            ),
          const Text(
            'Danh sách kênh Radio',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...controller.stations.map((station) {
            final isPlayingThis = s.source == AudioSourceMode.radio &&
                s.currentStationId == station.id;
            return AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              backgroundColor:
                  isPlayingThis ? AppColors.bgCard : AppColors.bgSurface,
              borderColor: isPlayingThis
                  ? AppColors.primaryBright.alphaPct(0.65)
                  : AppColors.border,
              onTap: () => controller.selectStation(station),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: (isPlayingThis
                              ? AppColors.primaryBright
                              : AppColors.textSecondary)
                          .alphaPct(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isPlayingThis
                          ? Icons.graphic_eq_rounded
                          : Icons.radio_rounded,
                      color: isPlayingThis
                          ? AppColors.primaryBright
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                station.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isPlayingThis
                                      ? AppColors.primaryBright
                                      : AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bgDeep,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                station.genre,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          station.url,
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
                  if (station.isCustom)
                    IconButton(
                      tooltip: 'Xóa kênh tùy chỉnh',
                      onPressed: () => controller.deleteRadioStation(station),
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

class _AddRadioStationSheet extends StatefulWidget {
  const _AddRadioStationSheet();

  @override
  State<_AddRadioStationSheet> createState() => _AddRadioStationSheetState();
}

class _AddRadioStationSheetState extends State<_AddRadioStationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();
  String _currentUrl = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _genreCtrl.dispose();
    super.dispose();
  }

  bool get _hasTlsOrAacWarning {
    final lower = _currentUrl.toLowerCase().trim();
    return lower.startsWith('https://') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.m3u8');
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<SpeakerController>();
    final messenger = ScaffoldMessenger.of(context);
    await controller.addRadioStation(
      name: _nameCtrl.text,
      url: _urlCtrl.text,
      genre: _genreCtrl.text,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Đã thêm kênh Radio "${_nameCtrl.text.trim()}"'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Thêm kênh Radio mới',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _nameCtrl.text = 'Chillout Radio HTTP';
                    _urlCtrl.text = 'http://stream.laut.fm/chillout';
                    _genreCtrl.text = 'Chill / Ambient';
                    setState(() => _currentUrl = _urlCtrl.text);
                  },
                  child: const Text('Điền mẫu'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên đài Radio',
                hintText: 'Ví dụ: VOV Giao thông / Jazz FM',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên đài' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _urlCtrl,
              onChanged: (v) => setState(() => _currentUrl = v),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL Stream (khuyên dùng http://...mp3)',
                hintText: 'http://example.com:8000/stream.mp3',
              ),
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return 'Vui lòng nhập URL stream';
                if (!text.startsWith('http://') && !text.startsWith('https://')) {
                  return 'URL phải bắt đầu bằng http:// hoặc https://';
                }
                return null;
              },
            ),
            if (_hasTlsOrAacWarning) ...[
              const SizedBox(height: 10),
              AppSurfaceCard(
                backgroundColor: AppColors.warning.alphaPct(0.12),
                borderColor: AppColors.warning.alphaPct(0.5),
                padding: const EdgeInsets.all(10),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: AppColors.warning, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lưu ý phần cứng: ESP32-C3 (400 KB RAM, không PSRAM) tối ưu cho HTTP MP3 không mã hóa TLS. Luồng HTTPS hoặc AAC/HLS có thể không giải mã được.',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _genreCtrl,
              decoration: const InputDecoration(
                labelText: 'Thể loại (tùy chọn)',
                hintText: 'Ví dụ: Jazz, Tin tức, Lofi',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.save_rounded),
                label: const Text('Lưu & Thêm vào danh sách'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
