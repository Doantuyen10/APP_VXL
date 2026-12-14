import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/state/speaker_controller.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:esp32_audio_app/utils/qr_parser.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  void _onBarcodeDetected(BarcodeCapture capture) {
    if (_isProcessing || capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;
    _handleRawQr(raw);
  }

  Future<void> _handleRawQr(String raw) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final payload = QrConnectionParser.parse(raw);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _QrResultSheet(
        payload: payload,
        onConfirm: () async {
          final controller = context.read<SpeakerController>();
          final summary = await controller.applyQrPayload(payload);
          if (!ctx.mounted) return;
          Navigator.of(ctx).pop();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(summary)),
          );
          if (payload.type != QrPayloadType.unknown) {
            Navigator.of(context).pop();
          }
        },
      ),
    );

    if (mounted) {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _showManualPasteDialog() async {
    final textCtrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        title: const Text('Nhập chuỗi QR thủ công', style: AppType.heading),
        content: TextField(
          controller: textCtrl,
          style: AppType.body,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText:
                'WIFI:T:WPA;S:TenWiFi;P:MatKhau;;\nhoặc BT:NAME=ESP32-BT;MAC=AA:BB:CC:11:22:33',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textCtrl.text.trim()),
            child: const Text('Phân tích QR'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (raw != null && raw.isNotEmpty) {
      await _handleRawQr(raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Quét QR WiFi và Bluetooth'),
        actions: [
          IconButton(
            tooltip: 'Bật hoặc tắt đèn flash',
            onPressed: () async {
              await _scannerController.toggleTorch();
              if (mounted) {
                setState(() => _torchOn = !_torchOn);
              }
            },
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? AppColors.accent : AppColors.inkPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Đổi camera',
            onPressed: _scannerController.switchCamera,
            icon: const Icon(Icons.cameraswitch_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: _onBarcodeDetected,
                  errorBuilder: (ctx, error, _) => Container(
                    color: AppColors.inkPrimary,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 56,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Không thể mở camera trực tiếp trên thiết bị này.',
                          textAlign: TextAlign.center,
                          style: AppType.bodyStrong.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bạn vẫn có thể dùng chế độ quét thử Demo hoặc nhập chuỗi QR bên dưới.',
                          textAlign: TextAlign.center,
                          style: AppType.small.copyWith(
                            color: Colors.white.alphaPct(0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.accent,
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.bgSurface,
              border: Border(top: BorderSide(color: AppColors.hairline)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Quét thử nhanh (Demo) hoặc nhập tay',
                        style: AppType.bodyStrong,
                      ),
                    ),
                    TextButton(
                      onPressed: _showManualPasteDialog,
                      child: const Text('Nhập chuỗi QR'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hỗ trợ QR WiFi chuẩn (WIFI:T:WPA;S:...;P:...), QR Bluetooth (BT:NAME=...;MAC=...) và QR tổng hợp ESP32AUDIO.',
                  style: AppType.small,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _handleRawQr(
                          'WIFI:T:WPA;S:Phong_Lab_VXL;P:esp32c3audio;;',
                        ),
                        child: const Text('QR WiFi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _handleRawQr(
                          'BT:NAME=ESP32-C3-BT-Audio;MAC=A4:C1:38:9F:22:01;PIN=0000',
                        ),
                        child: const Text('QR Bluetooth'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _handleRawQr(
                          'ESP32AUDIO:SSID=ESP32_Audio_Home;PASS=12345678;HOST=192.168.1.50;BT_NAME=ESP32-C3-BT-Audio;BT_MAC=A4:C1:38:9F:22:01',
                        ),
                        child: const Text('Combo WiFi+BT'),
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

class _QrResultSheet extends StatelessWidget {
  const _QrResultSheet({
    required this.payload,
    required this.onConfirm,
  });

  final QrConnectionPayload payload;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final isKnown = payload.type != QrPayloadType.unknown;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
          Text(_titleForType(payload.type), style: AppType.heading),
          const SizedBox(height: 14),
          if (payload.hasWifi) ...[
            const Text('Cấu hình WiFi cho ESP32-C3', style: AppType.bodyStrong),
            const SizedBox(height: 4),
            Text('SSID: ${payload.wifiSsid}', style: AppType.body),
            Text(
              'Bảo mật: ${payload.wifiSecurity ?? 'WPA'} · Mật khẩu: ${(payload.wifiPassword ?? '').isEmpty ? 'Không có' : 'Đã điền'}',
              style: AppType.small,
            ),
            if ((payload.espHost ?? '').isNotEmpty)
              Text(
                'Địa chỉ IP loa: ${payload.espHost}',
                style: AppType.tabular(AppType.small),
              ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.hairline),
            const SizedBox(height: 14),
          ],
          if (payload.hasBluetooth) ...[
            const Text('Module Bluetooth ngoài (Relay GPIO7)',
                style: AppType.bodyStrong),
            const SizedBox(height: 4),
            Text('Tên thiết bị: ${payload.btName ?? 'ESP32-C3-BT'}',
                style: AppType.body),
            if ((payload.btMac ?? '').isNotEmpty)
              Text('Địa chỉ MAC: ${payload.btMac}',
                  style: AppType.tabular(AppType.small)),
            const SizedBox(height: 4),
            const Text(
              'Loa sẽ bật Relay GPIO7 cấp nguồn cho module thu BT và chuyển chế độ phát sang Bluetooth.',
              style: AppType.small,
            ),
            const SizedBox(height: 16),
          ],
          if (!isKnown) ...[
            Text(
              'Nội dung QR chưa đúng định dạng WiFi hoặc Bluetooth:\n${payload.raw}',
              style: AppType.body.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 16),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isKnown ? onConfirm : () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: Text(isKnown ? 'Kết nối ngay' : 'Đóng'),
            ),
          ),
        ],
      ),
    );
  }

  String _titleForType(QrPayloadType type) {
    switch (type) {
      case QrPayloadType.wifi:
        return 'Phát hiện mã QR WiFi';
      case QrPayloadType.bluetooth:
        return 'Phát hiện mã QR Bluetooth';
      case QrPayloadType.combined:
        return 'Mã QR kết nối WiFi và Bluetooth';
      case QrPayloadType.unknown:
        return 'Không nhận diện được mã QR';
    }
  }
}
