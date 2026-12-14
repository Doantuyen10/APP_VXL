# Máy nghe nhạc và Radio Internet dùng ESP32-C3

Đề tài đồ án Vi xử lý / Hệ thống nhúng xây dựng thiết bị phát nhạc đa nguồn dùng **ESP32-C3-DevKitM-1** (RISC-V 160 MHz, 400 KB SRAM, không PSRAM) kết hợp ứng dụng điều khiển **Flutter** chạy trên **Android & Web**.

## Cấu trúc thư mục

```text
APP_VXL/
├── May_nghe_nhac_va_Radio_Internet_ESP32-C3.docx   # Tài liệu đề cương & thiết kế chi tiết
├── esp32_audio_app/                                # Ứng dụng Flutter (Android & Web)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/speaker_models.dart
│   │   ├── screens/                                # Phát nhạc, Thẻ SD, Radio, YouTube, Kết nối/QR
│   │   ├── services/                               # HTTP API ESP32, audio_service, YouTube
│   │   ├── state/speaker_controller.dart
│   │   ├── theme/app_theme.dart
│   │   ├── utils/                                  # Chuẩn hóa tên file FAT32, parse QR
│   │   └── widgets/                                # Lock-screen preview, Upload sheet, Mini player
│   ├── android/                                    # Cấu hình AudioService & quyền WiFi/BT/Camera
│   ├── web/
│   └── test/widget_test.dart
└── README.md
```

---

## Tính năng ứng dụng Flutter (`esp32_audio_app/`)

1. **Pop-up điều khiển trên màn hình khóa (Lock-screen Media Pop-up):**
   - Dùng `audio_service` (`SpeakerMediaHandler`) kết hợp `AudioServiceActivity` và foreground service `mediaPlayback` trong `AndroidManifest.xml` để giữ thông báo điều khiển (**Trước / Phát-Dừng / Sau / Dừng**) ngay cả khi tắt màn hình điện thoại.
   - Tích hợp sẵn hộp thoại **Xem thử Pop-up màn hình khóa** ngay trong app để kiểm thử trực quan.
2. **Chuyển chế độ phát (hoạt động loại trừ nhau):**
   - **Thẻ SD:** Phát tệp `.mp3` / `.wav` lưu trên MicroSD FAT32.
   - **Radio Internet:** Phát HTTP MP3 stream (kèm danh sách mẫu: Jazz FM, VOV1, VOV3, Lofi Beats, Classic FM).
   - **Bluetooth (mở rộng):** Điều khiển Relay DPDT qua `GPIO7` để bật/tắt nguồn và chuyển loa sang module thu Bluetooth 5.0 ngoài + khuếch đại PAM8403.
3. **Điều khiển phát nhạc & Âm lượng:**
   - Chọn bài/đài, Phát/Tạm dừng, Chuyển bài/đài trước-sau, tăng giảm âm lượng (`0–100%`) và tắt tiếng đồng bộ với MAX98357A.
4. **Tải nhạc từ điện thoại lên thẻ SD của loa:**
   - Chọn tệp `.mp3` / `.wav`, tự động bỏ dấu tiếng Việt và ký tự đặc biệt để hiển thị chuẩn trên màn hình ST7789 (240×240).
   - Tự động tạm dừng phát nhạc từ thẻ SD trong lúc upload để tránh tranh chấp bus SPI2; truyền theo gói nhỏ ~`4 KB`.
5. **Thêm kênh Radio Internet tùy chỉnh:**
   - Hỗ trợ thêm/xóa đài Radio trực tiếp trên app; tự động cảnh báo khi nhập URL `HTTPS` hoặc `AAC/HLS` (do ESP32-C3 không PSRAM ưu tiên HTTP MP3 không TLS).
6. **Tìm nhạc trực tiếp từ YouTube & Tải lên loa:**
   - Tìm kiếm trực tiếp bằng `youtube_explode_dart` (không cần API key), theo dõi 3 giai đoạn: *Tải từ YouTube → Đóng gói MP3 & chuẩn hóa tên FAT32 → Ghi từng gói 4 KB lên thẻ SD ESP32-C3*.
   - *(Ghi chú mở rộng: Nếu cần chuyển đổi trực tiếp container WebM/M4A sang MP3 128 kbps trên điện thoại trước khi gửi tới bộ giải mã `libhelix` của ESP32-C3, có thể gắn thêm `ffmpeg_kit_flutter_audio` tại `YoutubeService.fetchAudioStream`.)*
7. **Quét & tạo mã QR kết nối WiFi và Bluetooth:**
   - Hỗ trợ:
     - **QR WiFi chuẩn:** `WIFI:T:WPA;S:<ssid>;P:<password>;;`
     - **QR Bluetooth:** `BT:NAME=<name>;MAC=<mac>;PIN=<pin>` hoặc `bluetooth://...`
     - **QR tổng hợp ESP32:** `ESP32AUDIO:SSID=...;PASS=...;HOST=...;BT_NAME=...;BT_MAC=...` (hoặc JSON)
   - Có sẵn trình tạo mã QR chia sẻ thông tin kết nối của loa.

---

## Tóm tắt phần cứng & Kiến trúc ESP32-C3

### Sơ đồ chân (ESP32-C3-DevKitM-1)

| Chức năng | GPIO | Ghi chú |
|---|---|---|
| SPI SCK | `4` | Dùng chung màn hình ST7789 & thẻ MicroSD |
| SPI MOSI | `6` | Dùng chung |
| SPI MISO | `5` | Chỉ thẻ SD sử dụng |
| CS thẻ SD | `2` | Kéo lên 10 kΩ |
| CS màn hình | `8` | Kéo lên 10 kΩ |
| DC màn hình | `10` | RST nối chân `EN` |
| I2S BCLK / LRC / DIN | `0` / `1` / `3` | Đưa tới MAX98357A |
| Encoder A / B / SW | `18` / `19` / `9` | Tắt *USB CDC On Boot*; SW dùng chung nút BOOT |
| Điều khiển Relay (tùy chọn) | `7` | Chuyển loa DPDT & cấp nguồn module Bluetooth |

### Kiến trúc FreeRTOS & API giao tiếp với App

- **3 tác vụ FreeRTOS:** `audio_task` (ưu tiên Cao, stack 8 KB), `display_task` (Trung bình, stack 4 KB), `web_task` (Thấp, stack 6 KB); giao tiếp qua hàng đợi lệnh và mutex dùng chung (thêm mutex riêng bảo vệ bus SPI2).
- **HTTP API trên ESP32-C3:**

| Endpoint | Phương thức | Mô tả |
|---|---|---|
| `/status` | `GET` | Polling ~1s lấy nguồn phát, trạng thái, âm lượng, WiFi RSSI, Heap trống |
| `/cmd` | `POST` | Gửi lệnh JSON (`set_source`, `play`, `pause`, `stop`, `next`, `prev`, `play_track`, `play_radio`, `set_volume`, `mute`) |
| `/tracks` | `GET` / `DELETE` | Liệt kê hoặc xóa tệp `.mp3`/`.wav` trên thẻ SD |
| `/upload?name=...` | `POST` | Ghi luồng dữ liệu từng gói 4 KB vào thẻ MicroSD |
| `/radio`, `/radio/add` | `GET` / `POST` / `DELETE` | Quản lý danh sách đài Radio HTTP MP3 |
| `/wifi/config` | `POST` | Gửi SSID & mật khẩu WiFi mới cho ESP32-C3 |

---

## Hướng dẫn cài đặt & chạy ứng dụng Flutter

```bash
cd esp32_audio_app
flutter pub get

# Chạy kiểm thử unit & widget tests
flutter test

# Chạy trực tiếp bản Web trên Chrome
flutter run -d chrome

# Build bản Web
flutter build web

# Build APK Android (yêu cầu đã cài Android SDK)
flutter build apk --debug
```

> **Lưu ý:** Mặc định app khởi động ở **Chế độ Demo** (đầy đủ dữ liệu giả lập để trải nghiệm toàn bộ giao diện). Vào tab **Kết nối** để chuyển sang chế độ **Live** và nhập địa chỉ IP của mạch ESP32-C3 thật.

---

## Kế hoạch thực hiện đề tài (6 tuần)

1. **Tuần 1:** Lắp mạch, kiểm tra màn hình ST7789 + SD dùng chung SPI2, phát âm thử qua I2S.
2. **Tuần 2:** Phát WAV rồi MP3 từ thẻ SD; danh sách bài, chuyển bài.
3. **Tuần 3:** Tách 3 tác vụ FreeRTOS; giao diện màn hình và encoder KY-040.
4. **Tuần 4:** Web UI điều khiển, đồng bộ trạng thái; upload và xóa nhạc.
5. **Tuần 5:** Radio Internet; cấu hình WiFi bằng AP; lưu cài đặt NVS.
6. **Tuần 6:** Tích hợp, đo đạc (Heap, underrun, độ trễ, tốc độ upload), hoàn thiện báo cáo và mở rộng Bluetooth nếu kịp.
