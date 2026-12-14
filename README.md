# Máy nghe nhạc và Radio Internet dùng ESP32-C3

Đề tài đồ án Vi xử lý / Hệ thống nhúng xây dựng thiết bị phát nhạc đa nguồn dùng **ESP32-C3-DevKitM-1** (RISC-V 160 MHz, 400 KB SRAM, không PSRAM), tích hợp đồng bộ **3 giao diện người dùng** theo ngôn ngữ thiết kế tối giản **Architectural Silver & Graphite + Signal Vermilion**:

1. **Màn hình cục bộ ST7789 1.3" (`240 × 240`) + Nút xoay KY-040** (`esp32_c3_firmware/`)
2. **Web UI nhúng trong Flash LittleFS** (`esp32_c3_firmware/data/index.html`)
3. **Ứng dụng di động & Web Flutter** (`esp32_audio_app/`)

## Cấu trúc thư mục

```text
APP_VXL/
├── May_nghe_nhac_va_Radio_Internet_ESP32-C3.docx   # Tài liệu đề cương & thiết kế chi tiết
├── esp32_c3_firmware/                              # Firmware PlatformIO ESP32-C3
│   ├── platformio.ini                              # LovyanGFX, QRCode, ArduinoJson, LittleFS
│   ├── data/index.html                             # Web UI nhúng LittleFS (< 10 KB, chạy offline AP)
│   ├── include/
│   │   ├── pin_config.h                            # Phân bổ 13 GPIO + SPI2 + I2S + KY-040 + GPIO7
│   │   ├── tft_theme.h                             # Bảng màu RGB565 đồng bộ app Flutter
│   │   ├── app_state.h                             # Trạng thái dùng chung, DirtyFlags, chỉ số Mục 11
│   │   ├── tft_ui.h                                # Khai báo LGFX_ST7789_C3 & TftUi
│   │   └── web_server_ui.h                         # HTTP API + phục vụ LittleFS
│   └── src/
│       ├── tft_ui.cpp                              # 5 màn hình TFT (14.4 KB strip sprite, spiMutex)
│       ├── web_server_ui.cpp                       # /status, /cmd, /tracks, /upload, /radio, /wifi/config
│       └── main.cpp                                # 3 tác vụ FreeRTOS (audio, display, web) + NVS + AP
├── esp32_audio_app/                                # Ứng dụng Flutter (Android & Web)
│   ├── lib/                                        # Phát nhạc, SD, Radio, YouTube, QR, Mô phỏng TFT
│   ├── android/                                    # AudioService pop-up màn hình khóa + quyền WiFi/BT/Cam
│   └── test/widget_test.dart
└── README.md
```

---

## Kiến trúc đồng bộ 3 giao diện (theo Mục 7 & 8)

- **3 tác vụ FreeRTOS trên ESP32-C3:**
  - `audio_task` (Ưu tiên `3`, Stack `8 KB`): Nhận lệnh tuần tự từ `cmdQueue` (gom cả lệnh nút xoay KY-040, Web UI LittleFS và App Flutter), đảm bảo loại trừ nhau giữa `SD / Radio / Bluetooth` (Relay GPIO7), lưu cài đặt vào NVS `Preferences`, cập nhật thông số Heap / độ trễ / underrun.
  - `display_task` (Ưu tiên `2`, Stack `4 KB`): Xử lý ngắt encoder KY-040, debounce nhấn ngắn/nhấn giữ và vẽ lại từng vùng thay đổi (`DirtyFlags`) trên ST7789 qua `spiMutex`.
  - `web_task` (Ưu tiên `1`, Stack `6 KB`): Tự động chuyển sang Access Point (`ESP32-C3-Audio-Setup` tại `192.168.4.1`) nếu chưa kết nối được WiFi, phục vụ Web UI LittleFS và REST HTTP API.
- **Tính năng nổi bật trên 3 giao diện:**
  - **Màn hình TFT `240 × 240`:** Thanh chuyển chế độ `SD | Radio | BT`, icon kết nối theo chế độ (WiFi cung tròn ở Radio, Bluetooth ở BT, ẩn ở SD), Menu 5 mục, Danh sách bài/đài, Tiến trình Upload, và màn hình **tạo mã QR kết nối (`Combo / WiFi / BT`)** để App quét trực tiếp.
  - **Web UI LittleFS (`data/index.html`):** Hoạt động hoàn toàn offline ngay ở chế độ AP, polling `/status` mỗi `1s`, điều khiển phát nhạc, upload tệp `.mp3`/`.wav` có chuẩn hóa tên tiếng Việt bỏ dấu, thêm đài Radio, cấu hình WiFi và xem 6 chỉ số đánh giá (Mục 11).
  - **Ứng dụng Flutter (`esp32_audio_app/`):** Có thêm **Pop-up điều khiển khi tắt màn hình** (`audio_service`), **Tìm kiếm & tải nhạc từ YouTube lên loa**, **Quét & tạo mã QR WiFi/Bluetooth**, **Trình mô phỏng màn hình TFT `240 × 240` + nút xoay KY-040**.

---

## API giao tiếp & Chỉ số đánh giá (Mục 11)

| Endpoint | Phương thức | Mô tả |
|---|---|---|
| `/` | `GET` | Trả về Web UI từ LittleFS (`/index.html`) |
| `/status` | `GET` | Polling `1s` trả về nguồn phát, trạng thái, âm lượng, WiFi RSSI, Heap trống, Heap tối thiểu, Khối liên tục lớn nhất, Underrun, Độ trễ lệnh, Tốc độ upload |
| `/cmd` | `POST` | Gửi lệnh JSON (`set_source`, `play`, `pause`, `stop`, `next`, `prev`, `play_track`, `play_radio`, `set_volume`, `mute`) |
| `/tracks` | `GET` / `DELETE` | Liệt kê hoặc xóa tệp `.mp3`/`.wav` trên thẻ SD |
| `/upload?name=...` | `POST` | Ghi từng gói `4 KB` vào thẻ MicroSD (tạm dừng phát SD khi ghi, tự xóa tệp lỗi nếu ngắt kết nối) |
| `/radio`, `/radio/add` | `GET` / `POST` / `DELETE` | Quản lý danh sách đài Radio HTTP MP3 |
| `/wifi/config` | `POST` | Lưu SSID & mật khẩu vào NVS và chuyển sang chế độ WiFi STA |

---

## Chạy nhanh

### 1. Ứng dụng Flutter (Android & Web)
```bash
cd esp32_audio_app
flutter pub get
flutter test
flutter run -d chrome
```

### 2. Firmware ESP32-C3 (PlatformIO)
```bash
cd esp32_c3_firmware
pio run -t uploadfs   # Nạp LittleFS (data/index.html)
pio run -t upload     # Nạp firmware
```
