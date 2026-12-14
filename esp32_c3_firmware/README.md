# Firmware Màn Hình ST7789 (240 × 240) — ESP32-C3

Module firmware PlatformIO triển khai giao diện màn hình màu **ST7789 1.3" `240 × 240`** và nút xoay **KY-040** cho bo **ESP32-C3-DevKitM-1**, đồng bộ phong cách **Architectural Silver & Graphite + Signal Vermilion** với ứng dụng Flutter `esp32_audio_app`.

## Điểm nổi bật kỹ thuật
- **Tối ưu RAM cho ESP32-C3 (không PSRAM):** Không cấp phát framebuffer toàn màn hình (`115.2 KB`). Chỉ dùng 1 `LGFX_Sprite` dải ngang `240 × 30` (~`14.4 KB` SRAM) kết hợp cơ chế vẽ lại từng vùng thay đổi (`DirtyFlags`).
- **Chia sẻ bus SPI2 an toàn:** Dùng chung `SPI2_HOST` (`SCK=4, MOSI=6, MISO=5`) với thẻ MicroSD thông qua `g_spiMutex` (kéo lên `10 kΩ` cho `CS_SD=GPIO2` và `CS_TFT=GPIO8`).
- **Không xung đột USB-UART:** Đặt `-DARDUINO_USB_CDC_ON_BOOT=0` trong `platformio.ini` để dùng `GPIO18`/`GPIO19` cho Encoder KY-040.
- **4 màn hình giao diện trên TFT:**
  1. `SCREEN_NOW_PLAYING`: Thanh nguồn phát + vạch WiFi RSSI, mặt dial âm lượng trung tâm (24 vạch chia độ + cung tròn Vermilion), tên bài/đài, thanh trượt âm lượng phía dưới.
  2. `SCREEN_SOURCE_MENU` (Nhấn giữ Encoder): Chọn *Thẻ nhớ MicroSD / Radio Internet / Bluetooth A2DP / Danh sách bài*.
  3. `SCREEN_ITEM_LIST`: Cuộn chọn bài hát SD hoặc đài Radio (4 dòng hiển thị mượt).
  4. `SCREEN_UPLOAD`: Hiển thị tiến trình nhận gói `4 KB` qua Web UI/App khi đang ghi thẻ SD.

## Biên dịch và nạp code bằng PlatformIO
```bash
cd esp32_c3_firmware
pio run -t upload
pio device monitor
```
