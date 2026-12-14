import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/screens/qr_scanner_screen.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/qr_parser.dart';
import 'package:esp32_audio_app/widgets/lock_screen_popup_preview.dart';
import 'package:esp32_audio_app/widgets/tft_display_preview.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ConnectionQrScreen extends StatefulWidget {
  const ConnectionQrScreen({super.key});

  @override
  State<ConnectionQrScreen> createState() => _ConnectionQrScreenState();
}

class _ConnectionQrScreenState extends State<ConnectionQrScreen> {
  late final TextEditingController _ipCtrl;
  final TextEditingController _ssidCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final controller = context.read<SpeakerController>();
    _ipCtrl = TextEditingController(text: controller.state.espIp);
    _ssidCtrl.text = controller.state.wifiSsid;
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _ssidCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _showShareQrSheet(BuildContext context, SpeakerController controller) {
    final s = controller.state;
    final combinedPayload = QrConnectionParser.buildCombinedQr(
      wifiSsid: s.wifiSsid,
      wifiPassword: _passCtrl.text.isEmpty ? '12345678' : _passCtrl.text,
      espHost: s.espIp,
      btName: s.btDeviceName,
    );

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Mã QR kết nối nhanh loa ESP32-C3',
                style: AppType.heading),
            const SizedBox(height: 6),
            const Text(
              'Dùng điện thoại khác quét mã này để nhận đồng thời WiFi LAN, IP Web Server và thông tin Bluetooth.',
              textAlign: TextAlign.center,
              style: AppType.small,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.hairline),
              ),
              child: QrImageView(
                data: combinedPayload,
                version: QrVersions.auto,
                size: 210,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'WiFi: ${s.wifiSsid} · IP: ${s.espIp}\nBluetooth: ${s.btDeviceName}',
              textAlign: TextAlign.center,
              style: AppType.tabular(AppType.smallStrong),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SpeakerController>();
    final s = controller.state;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Kết nối và cài đặt', style: AppType.heading),
            ),
            TextButton.icon(
              onPressed: () => _showShareQrSheet(context, controller),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: const Text('Mã QR của loa'),
            ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const QrScannerScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: const Text('Quét QR WiFi và BT'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Flat surface container separated cleanly by 1px hairlines
        Container(
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Lock-screen Pop-up section
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Pop-up điều khiển khi tắt màn hình',
                            style: AppType.bodyStrong,
                          ),
                        ),
                        Switch(
                          value: s.lockScreenPopupEnabled,
                          onChanged: controller.setLockScreenPopupEnabled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hiển thị thẻ điều khiển phát nhạc trên màn hình khóa qua MediaSession khi loa ESP32-C3 đang phát.',
                      style: AppType.small,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 18,
                      runSpacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => LockScreenPopupPreview.show(context),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('Xem thử pop-up màn hình khóa'),
                        ),
                        TextButton.icon(
                          onPressed: () => TftDisplayPreview.show(context),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon:
                              const Icon(Icons.smart_display_outlined, size: 18),
                          label: const Text('Xem mô phỏng màn hình TFT 240×240'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),

              // 2. ESP32-C3 Connection Mode & IP
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kết nối mạch ESP32-C3',
                        style: AppType.bodyStrong),
                    const SizedBox(height: 4),
                    Text(
                      s.isDemoMode
                          ? 'Đang chạy chế độ Demo giả lập phần cứng. Chuyển sang Mạch thực tế để polling /status mỗi 1 giây.'
                          : 'Đang đồng bộ trực tiếp với mạch ESP32-C3 tại http://${s.espIp}.',
                      style: AppType.small,
                    ),
                    const SizedBox(height: 12),
                    HardwareSegmentedControl<bool>(
                      items: const [true, false],
                      selected: s.isDemoMode,
                      labelBuilder: (demo) =>
                          demo ? 'Chế độ Demo' : 'Mạch ESP32 thực tế',
                      onChanged: controller.setDemoMode,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ipCtrl,
                            style: AppType.tabular(AppType.body),
                            decoration: const InputDecoration(
                              labelText: 'Địa chỉ IP hoặc host ESP32-C3',
                              hintText: '192.168.1.50 hoặc 192.168.4.1',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () async {
                            await controller.updateEspIp(_ipCtrl.text);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Đã lưu IP loa: ${_ipCtrl.text.trim()}'),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 15,
                            ),
                          ),
                          child: const Text('Lưu IP'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () async {
                        _ipCtrl.text = '192.168.4.1';
                        await controller.connectToApSetupMode();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Đã chuyển sang IP cấu hình AP (192.168.4.1)',
                            ),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Kết nối nhanh chế độ AP (192.168.4.1)'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),

              // 3. WiFi Configuration
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Cấu hình WiFi của loa',
                              style: AppType.bodyStrong),
                        ),
                        Text(
                          '${s.wifiSsid} · ${s.wifiRssi} dBm',
                          style: AppType.tabular(AppType.small).copyWith(
                            color: s.wifiConnected
                                ? AppColors.semanticOk
                                : AppColors.semanticDanger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ssidCtrl,
                            style: AppType.body,
                            decoration: const InputDecoration(
                              labelText: 'Tên WiFi (SSID)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _passCtrl,
                            style: AppType.body,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Mật khẩu WiFi',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final msg = await controller.applyWifiConfig(
                          ssid: _ssidCtrl.text,
                          password: _passCtrl.text,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      },
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: const Text('Gửi cấu hình WiFi tới loa'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),

              // 4. Bluetooth Module Status
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Module Bluetooth ngoài (${s.btDeviceName})',
                            style: AppType.bodyStrong,
                          ),
                        ),
                        Text(
                          s.source == AudioSourceMode.bluetooth
                              ? 'Relay GPIO7 đang bật'
                              : 'Relay GPIO7 đang tắt',
                          style: AppType.small.copyWith(
                            color: s.source == AudioSourceMode.bluetooth
                                ? AppColors.accent
                                : AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'ESP32-C3 không hỗ trợ Bluetooth Classic nên dùng module thu Bluetooth 5.0 ngoài + PAM8403 qua Relay DPDT (GPIO7).',
                      style: AppType.small,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.hairline),

              // 5. Section 11 Evaluation Telemetry (plain typographic grid, zero nested boxes)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thông số đánh giá ESP32-C3 (400 KB SRAM)',
                      style: AppType.bodyStrong,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _DiagMetric(
                            label: 'Heap trống',
                            value: '${s.freeHeapKb} KB',
                          ),
                        ),
                        Expanded(
                          child: _DiagMetric(
                            label: 'Heap tối thiểu',
                            value: '${s.minFreeHeapKb} KB',
                          ),
                        ),
                        Expanded(
                          child: _DiagMetric(
                            label: 'Khối liên tục',
                            value: '${s.largestBlockKb} KB',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _DiagMetric(
                            label: 'Underrun',
                            value: '${s.underrunCount}',
                          ),
                        ),
                        Expanded(
                          child: _DiagMetric(
                            label: 'Độ trễ lệnh',
                            value: '${s.lastCmdLatencyMs} ms',
                          ),
                        ),
                        Expanded(
                          child: _DiagMetric(
                            label: 'Tốc độ upload',
                            value: '${s.lastUploadKbps} KB/s',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DiagMetric extends StatelessWidget {
  const _DiagMetric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.small),
        const SizedBox(height: 2),
        Text(value, style: AppType.tabular(AppType.heading)),
      ],
    );
  }
}
