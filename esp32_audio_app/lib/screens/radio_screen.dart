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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddRadioStationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;
    final activeStation = controller.currentStation;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text('Radio Internet', style: AppType.heading),
            ),
            FilledButton.icon(
              onPressed: () => _showAddStationSheet(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Thêm kênh Radio'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          activeStation != null
              ? (s.source == AudioSourceMode.radio
                  ? 'Đang phát: ${activeStation.name} · ${activeStation.genre}'
                  : 'Đài đã chọn: ${activeStation.name} · ${activeStation.genre}')
              : 'Danh sách luồng phát HTTP MP3 cho ESP32-C3',
          style: AppType.small,
        ),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: List.generate(controller.stations.length, (index) {
              final station = controller.stations[index];
              final isPlayingThis = s.source == AudioSourceMode.radio &&
                  s.currentStationId == station.id;
              return Column(
                children: [
                  if (index > 0)
                    const Divider(height: 1, color: AppColors.hairline),
                  InkWell(
                    onTap: () => controller.selectStation(station),
                    borderRadius: BorderRadius.vertical(
                      top: index == 0
                          ? const Radius.circular(12)
                          : Radius.zero,
                      bottom: index == controller.stations.length - 1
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
                              color: isPlayingThis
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
                                  station.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.bodyStrong.copyWith(
                                    color: isPlayingThis
                                        ? AppColors.accent
                                        : AppColors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${station.genre} · ${station.url}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.small,
                                ),
                              ],
                            ),
                          ),
                          if (station.isCustom)
                            IconButton(
                              tooltip: 'Xóa kênh tùy chỉnh',
                              onPressed: () =>
                                  controller.deleteRadioStation(station),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.inkMuted,
                                size: 20,
                              ),
                            )
                          else
                            Icon(
                              isPlayingThis
                                  ? Icons.equalizer_rounded
                                  : Icons.play_arrow_rounded,
                              color: isPlayingThis
                                  ? AppColors.accent
                                  : AppColors.inkMuted,
                              size: 20,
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
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Thêm kênh Radio mới', style: AppType.heading),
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
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameCtrl,
              style: AppType.body,
              decoration: const InputDecoration(
                labelText: 'Tên đài Radio',
                hintText: 'Ví dụ: VOV Giao thông hoặc Jazz FM',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Vui lòng nhập tên đài'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _urlCtrl,
              style: AppType.body,
              onChanged: (v) => setState(() => _currentUrl = v),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ stream HTTP MP3',
                hintText: 'http://example.com:8000/stream.mp3',
              ),
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return 'Vui lòng nhập đường dẫn stream';
                if (!text.startsWith('http://') &&
                    !text.startsWith('https://')) {
                  return 'Đường dẫn phải bắt đầu bằng http:// hoặc https://';
                }
                return null;
              },
            ),
            if (_hasTlsOrAacWarning) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.semanticWarning.alphaPct(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'ESP32-C3 tối ưu cho HTTP MP3 không mã hóa TLS. Luồng HTTPS hoặc AAC/HLS có thể không giải mã được trên RAM nội bộ.',
                  style: AppType.small.copyWith(color: AppColors.inkPrimary),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _genreCtrl,
              style: AppType.body,
              decoration: const InputDecoration(
                labelText: 'Thể loại (tùy chọn)',
                hintText: 'Ví dụ: Jazz, Tin tức, Lofi',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: const Text('Lưu và thêm vào danh sách'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
