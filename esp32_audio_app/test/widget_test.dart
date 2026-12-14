import 'package:esp32_audio_app/main.dart';
import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/services/media_notification_service.dart';
import 'package:esp32_audio_app/utils/filename_normalizer.dart';
import 'package:esp32_audio_app/utils/qr_parser.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FilenameNormalizer strips Vietnamese diacritics for ST7789 & FAT32', () {
    final normalized = FilenameNormalizer.normalizeForSd(
      'Em Của Ngày Hôm Qua (Acoustic Cover).mp3',
    );
    expect(normalized, 'Em_Cua_Ngay_Hom_Qua_Acoustic_Cover.mp3');
  });

  test('QrConnectionParser parses WiFi, Bluetooth, and Combined QR', () {
    final wifi = QrConnectionParser.parse('WIFI:T:WPA;S:Lab_VXL;P:12345678;;');
    expect(wifi.type, QrPayloadType.wifi);
    expect(wifi.wifiSsid, 'Lab_VXL');
    expect(wifi.wifiPassword, '12345678');

    final bt = QrConnectionParser.parse(
      'BT:NAME=ESP32-C3-BT;MAC=AA:BB:CC:11:22:33;PIN=0000',
    );
    expect(bt.type, QrPayloadType.bluetooth);
    expect(bt.btName, 'ESP32-C3-BT');
    expect(bt.btMac, 'AA:BB:CC:11:22:33');

    final combo = QrConnectionParser.parse(
      'ESP32AUDIO:SSID=HomeWiFi;PASS=pass123;HOST=192.168.1.50;BT_NAME=ESP32-BT;BT_MAC=11:22:33:44:55:66',
    );
    expect(combo.type, QrPayloadType.combined);
    expect(combo.espHost, '192.168.1.50');
    expect(combo.hasWifi, true);
    expect(combo.hasBluetooth, true);
  });

  testWidgets('Esp32AudioApp renders main player navigation', (tester) async {
    await tester.pumpWidget(
      Esp32AudioApp(mediaHandler: SpeakerMediaHandler()),
    );
    expect(find.text('Phát nhạc'), findsOneWidget);
    expect(find.text('Thẻ SD'), findsWidgets);
    expect(find.text('Radio'), findsWidgets);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Kết nối'), findsOneWidget);
  });

  testWidgets('TftDisplayPreview opens and responds to KY-040 encoder controls',
      (tester) async {
    await tester.pumpWidget(
      Esp32AudioApp(mediaHandler: SpeakerMediaHandler()),
    );

    final tftBtn = find.byTooltip('Mô phỏng màn hình TFT 240×240');
    expect(tftBtn, findsOneWidget);
    await tester.tap(tftBtn);
    await tester.pumpAndSettle();

    expect(find.text('Màn hình ST7789 (240 × 240)'), findsOneWidget);
    expect(find.text('Âm lượng'), findsOneWidget);
    // Initial mode is Radio -> WiFi icon shown, Bluetooth icon hidden
    expect(find.byKey(const ValueKey<String>('tft_wifi_icon')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('tft_bt_icon')), findsNothing);

    // Long press opens Source Menu ("Nguồn phát & QR")
    await tester.tap(find.text('Giữ'));
    await tester.pumpAndSettle();
    expect(find.text('Nguồn phát & QR'), findsOneWidget);
    expect(find.text('Thẻ nhớ MicroSD'), findsOneWidget);
    expect(find.text('Mã QR kết nối'), findsOneWidget);

    // Select SD mode (menu index 0) -> both WiFi and Bluetooth icons hidden
    await tester.tap(find.text('Nhấn'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('tft_wifi_icon')), findsNothing);
    expect(find.byKey(const ValueKey<String>('tft_bt_icon')), findsNothing);

    // Long press -> rotate 2 steps to Bluetooth A2DP -> Bluetooth icon shown
    await tester.tap(find.text('Giữ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhấn'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('tft_wifi_icon')), findsNothing);
    expect(find.byKey(const ValueKey<String>('tft_bt_icon')), findsOneWidget);

    // Long press -> rotate 2 more steps to "Mã QR kết nối" -> open QR screen
    await tester.tap(find.text('Giữ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhấn'));
    await tester.pumpAndSettle();
    expect(find.text('Quét QR kết nối'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('tft_qr_image')), findsOneWidget);
    expect(find.text('Combo'), findsOneWidget);

    // Rotate KY-040 on QR screen cycles Combo -> WiFi -> BT
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    expect(find.text('WiFi'), findsOneWidget);
    await tester.tap(find.text('Xoay +'));
    await tester.pumpAndSettle();
    expect(find.text('BT'), findsWidgets);
  });
}
