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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
        title: const Text('Nhập chuỗi QR thủ công'),
        content: TextField(
          controller: textCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'WIFI:T:WPA;S:TenWiFi;P:MatKhau;;\nhoặc BT:NAME=ESP32-BT;MAC=AA:BB:CC:11:22:33',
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
      appBar: AppBar(
        title: const Text('Quét QR WiFi & Bluetooth'),
        actions: [
          IconButton(
            tooltip: 'Bật/tắt đèn flash',
            onPressed: () async {
              await _scannerController.toggleTorch();
              if (mounted) {
                setState(() => _torchOn = !_torchOn);
              }
            },
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? AppColors.warning : AppColors.textPrimary,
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
                    color: AppColors.bgDeep,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 64,
                          color: AppColors.primaryBright,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Không thể mở camera trực tiếp trên thiết bị này.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bạn vẫn có thể dùng nút "Quét thử (Demo)" hoặc nhập chuỗi QR bên dưới.\n(${error.errorCode.name})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Scanner framing overlay
                Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.primaryBright,
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.alphaPct(0.25),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 18,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgDeep.alphaPct(0.84),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'Hỗ trợ mã QR WiFi chuẩn (WIFI:T:WPA;S:...;P:...), mã QR Bluetooth (BT:NAME=...;MAC=...) và QR tổng hợp ESP32AUDIO.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: AppColors.bgSurface,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Quét thử nhanh (Demo)',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showManualPasteDialog,
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Nhập tay'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.wifi_rounded,
                          size: 16, color: AppColors.wifiGreen),
                      label: const Text('QR WiFi chuẩn'),
                      onPressed: () => _handleRawQr(
                        'WIFI:T:WPA;S:Phong_Lab_VXL;P:esp32c3audio;;',
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.bluetooth_rounded,
                          size: 16, color: AppColors.warning),
                      label: const Text('QR Bluetooth'),
                      onPressed: () => _handleRawQr(
                        'BT:NAME=ESP32-C3-BT-Audio;MAC=A4:C1:38:9F:22:01;PIN=0000',
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.qr_code_2_rounded,
                          size: 16, color: AppColors.primaryBright),
                      label: const Text('QR Combo WiFi + BT'),
                      onPressed: () => _handleRawQr(
                        'ESP32AUDIO:SSID=ESP32_Audio_Home;PASS=12345678;HOST=192.168.1.50;BT_NAME=ESP32-C3-BT-Audio;BT_MAC=A4:C1:38:9F:22:01',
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
            children: [
              Icon(
                isKnown ? Icons.verified_rounded : Icons.warning_amber_rounded,
                color: isKnown ? AppColors.wifiGreen : AppColors.warning,
                size: 26,
              ),
              const SizedBox(width: 10),
              Text(
                _titleForType(payload.type),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (payload.hasWifi)
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.wifi_rounded,
                          color: AppColors.wifiGreen, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Cấu hình WiFi cho ESP32-C3',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('SSID: ${payload.wifiSsid}',
                      style: const TextStyle(color: AppColors.textPrimary)),
                  Text(
                    'Mật khẩu: ${(payload.wifiPassword ?? '').isEmpty ? '(Không có)' : '••••••••'} (${payload.wifiSecurity ?? 'WPA'})',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                  ),
                  if ((payload.espHost ?? '').isNotEmpty)
                    Text(
                      'Địa chỉ IP loa: ${payload.espHost}',
                      style: const TextStyle(
                          color: AppColors.primaryBright, fontSize: 13),
                    ),
                ],
              ),
            ),
          if (payload.hasBluetooth)
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.bluetooth_connected_rounded,
                          color: AppColors.warning, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Module Bluetooth ngoài (Relay GPIO7)',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Tên thiết bị: ${payload.btName ?? 'ESP32-C3-BT'}',
                      style: const TextStyle(color: AppColors.textPrimary)),
                  if ((payload.btMac ?? '').isNotEmpty)
                    Text(
                      'Địa chỉ MAC: ${payload.btMac}',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                  const SizedBox(height: 4),
                  const Text(
                    'Khi xác nhận, loa sẽ bật Relay GPIO7 cấp nguồn cho module thu BT và chuyển chế độ phát sang Bluetooth.',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (!isKnown)
            AppSurfaceCard(
              backgroundColor: AppColors.bgCard,
              child: Text(
                'Nội dung QR chưa đúng định dạng WiFi/Bluetooth:\n${payload.raw}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isKnown ? onConfirm : () => Navigator.of(context).pop(),
              icon: Icon(isKnown ? Icons.bolt_rounded : Icons.close_rounded),
              label: Text(isKnown ? 'Kết nối ngay' : 'Đóng'),
              style: FilledButton.styleFrom(
                backgroundColor:
                    isKnown ? AppColors.primary : AppColors.border,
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

  String _titleForType(QrPayloadType type) {
    switch (type) {
      case QrPayloadType.wifi:
        return 'Phát hiện mã QR WiFi';
      case QrPayloadType.bluetooth:
        return 'Phát hiện mã QR Bluetooth';
      case QrPayloadType.combined:
        return 'Mã QR Combo WiFi & Bluetooth';
      case QrPayloadType.unknown:
        return 'Không nhận diện được mã QR';
    }
  }
}
