import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/screens/qr_scanner_screen.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/qr_parser.dart';
import 'package:esp32_audio_app/widgets/lock_screen_popup_preview.dart';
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Mã QR kết nối nhanh Loa ESP32-C3',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Dùng điện thoại khác quét mã này để nhận đồng thời WiFi LAN, IP Web Server và thông tin Bluetooth.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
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
              'WiFi: ${s.wifiSsid} • IP: ${s.espIp}\nBT: ${s.btDeviceName}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryBright,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kết nối, QR & Cài đặt'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // QR Actions Row
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const QrScannerScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  label: const Text('Quét QR WiFi / BT'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showShareQrSheet(context, controller),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Mã QR của loa'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBright,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Lock-Screen Pop-up Settings Card
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.phonelink_lock_rounded,
                        color: AppColors.primaryBright),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Pop-up điều khiển khi tắt màn hình',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Switch(
                      value: s.lockScreenPopupEnabled,
                      onChanged: controller.setLockScreenPopupEnabled,
                    ),
                  ],
                ),
                const Text(
                  'Hiển thị thẻ điều khiển Play/Pause, Chuyển bài/đài trên màn hình khóa điện thoại qua MediaSession khi loa ESP32-C3 đang phát.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => LockScreenPopupPreview.show(context),
                    icon: const Icon(Icons.visibility_rounded, size: 18),
                    label: const Text('Xem thử Pop-up màn hình khóa'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ESP32-C3 Connection Mode & IP
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.memory_rounded,
                        color: AppColors.wifiGreen),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Chế độ kết nối ESP32-C3',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(s.isDemoMode ? 'Demo' : 'Live'),
                      selected: !s.isDemoMode,
                      onSelected: (live) => controller.setDemoMode(!live),
                    ),
                  ],
                ),
                Text(
                  s.isDemoMode
                      ? 'Đang chạy Chế độ Demo (giả lập phần cứng). Tắt Demo để polling API /status mỗi 1 giây tới mạch thật.'
                      : 'Đang kết nối phần cứng thật tại http://${s.espIp}.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ipCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Địa chỉ IP / Host ESP32-C3',
                          hintText: '192.168.1.50 hoặc 192.168.4.1',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () async {
                        await controller.updateEspIp(_ipCtrl.text);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Đã lưu IP loa: ${_ipCtrl.text.trim()}'),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                      child: const Text('Lưu IP'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // WiFi Configuration Card
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.wifi_rounded, color: AppColors.wifiGreen),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Cấu hình WiFi (${s.wifiSsid})',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${s.wifiRssi} dBm',
                      style: const TextStyle(
                        color: AppColors.wifiGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ssidCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên WiFi (SSID)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu WiFi',
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final msg = await controller.applyWifiConfig(
                        ssid: _ssidCtrl.text,
                        password: _passCtrl.text,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(msg)));
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Gửi cấu hình WiFi tới loa'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Bluetooth Hardware Module Card
          AppSurfaceCard(
            borderColor: AppColors.warning.alphaPct(0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bluetooth_audio_rounded,
                        color: AppColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bluetooth A2DP (${s.btDeviceName})',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (s.source == AudioSourceMode.bluetooth
                                ? AppColors.warning
                                : AppColors.border)
                            .alphaPct(0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        s.source == AudioSourceMode.bluetooth
                            ? 'RELAY ON'
                            : 'RELAY OFF',
                        style: TextStyle(
                          color: s.source == AudioSourceMode.bluetooth
                              ? AppColors.warning
                              : AppColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'ESP32-C3 không có Bluetooth Classic, sử dụng module thu Bluetooth 5.0 ngoài + PAM8403 qua Relay DPDT (GPIO7).',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ESP32-C3 System Diagnostics (Section 11)
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Thông số bộ nhớ ESP32-C3 (400 KB SRAM)',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DiagMetric(
                        label: 'Heap trống',
                        value: '${s.freeHeapKb} KB',
                        color: AppColors.wifiGreen,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DiagMetric(
                        label: 'Khối liên tục lớn nhất',
                        value: '${s.largestBlockKb} KB',
                        color: AppColors.primaryBright,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagMetric extends StatelessWidget {
  const _DiagMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
