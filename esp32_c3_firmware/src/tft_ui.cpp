#include "tft_ui.h"

#include <qrcode.h>

#include <cmath>
#include <cstdio>
#include <cstring>

namespace {
constexpr float kDegToRad = 0.0174532925f;
}

bool TftUi::begin(SemaphoreHandle_t spiMutex) {
  _spiMutex = spiMutex;
  if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(200)) != pdTRUE) {
    return false;
  }

  _tft.init();
  _tft.setRotation(0);
  _tft.setSwapBytes(true);
  _tft.fillScreen(TftTheme::BG_CANVAS);

  // Allocate single 240x30 strip sprite (~14.4 KB SRAM) for flicker-free text
  _strip.setColorDepth(16);
  _strip.createSprite(TftTheme::STRIP_W, TftTheme::STRIP_H);

  if (_spiMutex) {
    xSemaphoreGive(_spiMutex);
  }
  return true;
}

void TftUi::render(const SharedAppState& state, ItemNameLookup lookup) {
  uint16_t dirty = state.dirtyFlags;
  if (state.screen != _lastScreen) {
    dirty = DIRTY_FULL;
    _lastScreen = state.screen;
  }
  if (dirty == DIRTY_NONE) return;

  if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(50)) != pdTRUE) {
    return; // Yield back if MicroSD currently owns SPI2
  }

  _tft.startWrite();
  switch (state.screen) {
    case SCREEN_NOW_PLAYING:
      drawNowPlaying(state, dirty);
      break;
    case SCREEN_SOURCE_MENU:
      drawSourceMenu(state);
      break;
    case SCREEN_ITEM_LIST:
      drawItemList(state, lookup);
      break;
    case SCREEN_UPLOAD:
      drawUploadScreen(state);
      break;
    case SCREEN_QR_CONNECT:
      drawQrScreen(state);
      break;
  }
  _tft.endWrite();

  if (_spiMutex) {
    xSemaphoreGive(_spiMutex);
  }
}

void TftUi::drawNowPlaying(const SharedAppState& state, uint16_t dirty) {
  if (dirty == DIRTY_FULL) {
    _tft.fillScreen(TftTheme::BG_CANVAS);
  }
  if (dirty & DIRTY_TOP_BAR) {
    drawTopBar(state);
  }
  if (dirty & DIRTY_DIAL) {
    drawAcousticDial(state);
  }
  if (dirty & DIRTY_TITLE) {
    drawTitleRegion(state);
  }
  if (dirty & DIRTY_VOLUME) {
    drawVolumeFader(state);
  }
}

void TftUi::drawTopBar(const SharedAppState& state) {
  _tft.fillRect(0, 0, TftTheme::WIDTH, TftTheme::TOP_BAR_H, TftTheme::BG_CANVAS);

  // Clear 3-mode strip on left (SD | Radio | BT) with 2px Vermilion underline
  struct ModeTab {
    AudioSource src;
    const char* label;
    int x;
    int w;
  };
  static const ModeTab kTabs[3] = {
      {SRC_SD, "SD", 12, 28},
      {SRC_RADIO, "Radio", 52, 46},
      {SRC_BLUETOOTH, "BT", 110, 28},
  };

  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(middle_center);

  for (int i = 0; i < 3; ++i) {
    const bool active = (state.source == kTabs[i].src);
    _tft.setTextColor(active ? TftTheme::INK_PRIMARY : TftTheme::INK_MUTED,
                      TftTheme::BG_CANVAS);
    _tft.drawString(kTabs[i].label, kTabs[i].x + kTabs[i].w / 2,
                    TftTheme::TOP_BAR_H / 2 - 1);
    if (active) {
      _tft.fillRect(kTabs[i].x, TftTheme::TOP_BAR_H - 2, kTabs[i].w, 2,
                    TftTheme::ACCENT);
    }
  }

  // Mode-aware wireless indicator on right:
  // Radio -> WiFi arcs, Bluetooth -> Bluetooth rune, SD -> hidden
  if (state.source == SRC_RADIO) {
    drawWifiIcon(TftTheme::WIDTH - 24, 17, state.wifiConnected, state.wifiRssi);
  } else if (state.source == SRC_BLUETOOTH) {
    drawBluetoothIcon(TftTheme::WIDTH - 22, TftTheme::TOP_BAR_H / 2);
  }

  // 1px architectural hairline
  _tft.drawFastHLine(0, TftTheme::TOP_BAR_H, TftTheme::WIDTH, TftTheme::HAIRLINE);
}

void TftUi::drawWifiIcon(int cx, int cy, bool connected, int8_t rssi) {
  int level = 0;
  if (connected) {
    if (rssi >= -60) level = 3;
    else if (rssi >= -75) level = 2;
    else level = 1;
  }

  const int originY = cy + 5;
  const uint16_t activeCol =
      connected ? TftTheme::SEMANTIC_OK : TftTheme::SEMANTIC_ERR;

  _tft.fillCircle(cx, originY, 2, activeCol);

  const int radii[3] = {5, 9, 13};
  for (int i = 0; i < 3; ++i) {
    const uint16_t col =
        (connected && i < level) ? TftTheme::SEMANTIC_OK : TftTheme::HAIRLINE;
    _tft.fillArc(cx, originY, radii[i], radii[i] + 1, 225, 315, col);
  }

  if (!connected) {
    _tft.drawLine(cx - 8, cy + 7, cx + 8, cy - 9, TftTheme::SEMANTIC_ERR);
  }
}

void TftUi::drawBluetoothIcon(int cx, int cy) {
  const uint16_t col = TftTheme::ACCENT;
  _tft.drawLine(cx, cy - 7, cx, cy + 7, col);
  _tft.drawLine(cx, cy - 7, cx + 4, cy - 3, col);
  _tft.drawLine(cx + 4, cy - 3, cx - 4, cy + 3, col);
  _tft.drawLine(cx, cy + 7, cx + 4, cy + 3, col);
  _tft.drawLine(cx + 4, cy + 3, cx - 4, cy - 3, col);
}

void TftUi::drawAcousticDial(const SharedAppState& state) {
  const int cx = TftTheme::DIAL_CX;
  const int cy = TftTheme::DIAL_CY;
  const int r = TftTheme::DIAL_OUTER_R;

  // Clear dial bounding box cleanly
  _tft.fillRect(cx - r - 8, cy - r - 8, (r + 8) * 2, (r + 8) * 2,
                TftTheme::BG_CANVAS);

  // Recessed machined dial platter
  _tft.fillCircle(cx, cy, r, TftTheme::BG_SURFACE);
  _tft.drawCircle(cx, cy, r, TftTheme::HAIRLINE);

  // 24 radial encoder ticks (135 deg -> 405 deg)
  const float volFrac = state.muted ? 0.0f : (state.volume / 100.0f);
  constexpr int kTicks = 24;
  for (int i = 0; i <= kTicks; ++i) {
    const float t = static_cast<float>(i) / kTicks;
    const float rad = (135.0f + t * 270.0f) * kDegToRad;
    const bool major = (i % 6 == 0);
    const int rIn = r - (major ? 7 : 4);
    const int rOut = r - 1;
    const int x1 = cx + static_cast<int>(std::cos(rad) * rIn);
    const int y1 = cy + static_cast<int>(std::sin(rad) * rIn);
    const int x2 = cx + static_cast<int>(std::cos(rad) * rOut);
    const int y2 = cy + static_cast<int>(std::sin(rad) * rOut);
    const uint16_t col = (volFrac > 0.0f && t <= volFrac)
                             ? TftTheme::ACCENT
                             : (major ? TftTheme::INK_MUTED : TftTheme::HAIRLINE);
    _tft.drawLine(x1, y1, x2, y2, col);
  }

  // Distinct inner geometry per source mode
  if (state.source == SRC_SD) {
    _tft.drawCircle(cx, cy, r - 11, TftTheme::HAIRLINE);
    _tft.drawCircle(cx, cy, r - 17, TftTheme::HAIRLINE);
  } else if (state.source == SRC_RADIO) {
    const int arcOuter = r - 11;
    const int arcInner = r - 14;
    _tft.fillArc(cx, cy, arcInner, arcOuter, 135, 405, TftTheme::BG_WELL);
    if (volFrac > 0.01f) {
      const float endDeg = 135.0f + volFrac * 270.0f;
      _tft.fillArc(cx, cy, arcInner, arcOuter, 135, endDeg, TftTheme::ACCENT);
    }
  } else {
    _tft.drawArc(cx, cy, 24, 26, 310, 50, TftTheme::ACCENT);
    _tft.drawArc(cx, cy, 24, 26, 130, 230, TftTheme::ACCENT);
  }

  // Center graphite hub with Play/Pause/BT symbol
  _tft.fillCircle(cx, cy, 16, TftTheme::INK_PRIMARY);
  if (state.source == SRC_BLUETOOTH) {
    drawBluetoothIcon(cx, cy);
  } else if (state.playback == PB_PLAYING) {
    _tft.fillRect(cx - 5, cy - 6, 3, 12, TftTheme::BG_SURFACE);
    _tft.fillRect(cx + 2, cy - 6, 3, 12, TftTheme::BG_SURFACE);
  } else {
    _tft.fillTriangle(cx - 4, cy - 7, cx - 4, cy + 7, cx + 7, cy,
                      TftTheme::ACCENT);
  }
}

void TftUi::drawTitleRegion(const SharedAppState& state) {
  char cleanTitle[32];
  char cleanSub[38];
  truncateText(state.title, cleanTitle, 20);
  truncateText(state.subtitle, cleanSub, 30);

  // Strip 1: Main Track / Station Title
  _strip.fillSprite(TftTheme::BG_CANVAS);
  _strip.setFont(&fonts::Font4);
  _strip.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _strip.setTextDatum(middle_center);
  _strip.drawString(cleanTitle, TftTheme::STRIP_W / 2, TftTheme::STRIP_H / 2);
  _strip.pushSprite(0, TftTheme::TITLE_Y - 6);

  // Strip 2: Status & Subtitle
  _strip.fillSprite(TftTheme::BG_CANVAS);
  _strip.setFont(&fonts::Font2);
  _strip.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _strip.setTextDatum(middle_center);
  _strip.drawString(cleanSub, TftTheme::STRIP_W / 2, TftTheme::STRIP_H / 2);
  _strip.pushSprite(0, TftTheme::SUBTITLE_Y - 4);
}

void TftUi::drawVolumeFader(const SharedAppState& state) {
  _tft.drawFastHLine(0, TftTheme::VOLUME_DIV_Y, TftTheme::WIDTH,
                     TftTheme::HAIRLINE);
  _tft.fillRect(0, TftTheme::VOLUME_DIV_Y + 1, TftTheme::WIDTH,
                TftTheme::HEIGHT - TftTheme::VOLUME_DIV_Y - 1,
                TftTheme::BG_CANVAS);

  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(top_left);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString("Am luong", 16, TftTheme::VOLUME_LABEL_Y);

  char volBuf[12];
  if (state.muted) {
    std::snprintf(volBuf, sizeof(volBuf), "Tat");
  } else {
    std::snprintf(volBuf, sizeof(volBuf), "%u%%", state.volume);
  }
  _tft.setTextDatum(top_right);
  _tft.setTextColor(state.muted ? TftTheme::SEMANTIC_ERR : TftTheme::ACCENT,
                    TftTheme::BG_CANVAS);
  _tft.drawString(volBuf, TftTheme::WIDTH - 16, TftTheme::VOLUME_LABEL_Y);

  const int tx = TftTheme::VOLUME_TRACK_X;
  const int ty = TftTheme::VOLUME_TRACK_Y;
  const int tw = TftTheme::VOLUME_TRACK_W;
  const int th = TftTheme::VOLUME_TRACK_H;
  const int fillW = state.muted ? 0 : ((tw * state.volume) / 100);

  _tft.fillRoundRect(tx, ty, tw, th, 2, TftTheme::HAIRLINE);
  if (fillW > 0) {
    _tft.fillRoundRect(tx, ty, fillW, th, 2, TftTheme::ACCENT);
  }
  _tft.fillCircle(tx + fillW, ty + (th / 2), 6, TftTheme::INK_PRIMARY);
}

void TftUi::drawSourceMenu(const SharedAppState& state) {
  static const char* kMenuItems[5] = {
      "The nho MicroSD",
      "Radio Internet",
      "Bluetooth A2DP",
      "Danh sach bai / dai",
      "Ma QR ket noi",
  };

  _tft.fillScreen(TftTheme::BG_CANVAS);
  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(middle_left);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString("Nguon phat & QR", 14, TftTheme::MENU_HEADER_H / 2);
  _tft.drawFastHLine(0, TftTheme::MENU_HEADER_H, TftTheme::WIDTH,
                     TftTheme::HAIRLINE);

  for (int i = 0; i < 5; ++i) {
    const int y = TftTheme::MENU_HEADER_H + 1 + i * TftTheme::MENU_ROW_H;
    const bool selected = (state.menuIndex == i);
    const bool isActiveSource =
        (i < 3 && static_cast<uint8_t>(state.source) == i);

    _tft.fillRect(0, y, TftTheme::WIDTH, TftTheme::MENU_ROW_H,
                  selected ? TftTheme::BG_WELL : TftTheme::BG_SURFACE);
    if (selected) {
      _tft.fillRect(0, y, 4, TftTheme::MENU_ROW_H, TftTheme::ACCENT);
    }

    _tft.setTextDatum(middle_left);
    _tft.setTextColor(selected ? TftTheme::ACCENT : TftTheme::INK_PRIMARY,
                      selected ? TftTheme::BG_WELL : TftTheme::BG_SURFACE);
    _tft.drawString(kMenuItems[i], 14, y + TftTheme::MENU_ROW_H / 2);

    if (isActiveSource) {
      _tft.fillCircle(TftTheme::WIDTH - 18, y + TftTheme::MENU_ROW_H / 2, 4,
                      TftTheme::ACCENT);
    }

    _tft.drawFastHLine(0, y + TftTheme::MENU_ROW_H - 1, TftTheme::WIDTH,
                       TftTheme::HAIRLINE);
  }

  _tft.setTextDatum(middle_center);
  _tft.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _tft.drawString("Xoay: chon  |  Nhan: OK", TftTheme::WIDTH / 2, 226);
}

void TftUi::drawItemList(const SharedAppState& state, ItemNameLookup lookup) {
  _tft.fillScreen(TftTheme::BG_CANVAS);

  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(middle_left);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString(state.source == SRC_RADIO ? "Kenh Radio" : "Thu vien SD",
                  14, TftTheme::LIST_HEADER_H / 2);

  char idxBuf[16];
  std::snprintf(idxBuf, sizeof(idxBuf), "%u/%u",
                state.itemCount == 0 ? 0 : (state.listIndex + 1),
                state.itemCount);
  _tft.setTextDatum(middle_right);
  _tft.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _tft.drawString(idxBuf, TftTheme::WIDTH - 14, TftTheme::LIST_HEADER_H / 2);
  _tft.drawFastHLine(0, TftTheme::LIST_HEADER_H, TftTheme::WIDTH,
                     TftTheme::HAIRLINE);

  const uint8_t windowStart =
      (state.listIndex >= TftTheme::LIST_VISIBLE_ROWS)
          ? (state.listIndex - TftTheme::LIST_VISIBLE_ROWS + 1)
          : 0;

  for (int row = 0; row < TftTheme::LIST_VISIBLE_ROWS; ++row) {
    const uint8_t idx = windowStart + row;
    const int y = TftTheme::LIST_HEADER_H + 1 + row * TftTheme::LIST_ROW_H;
    if (idx >= state.itemCount) {
      _tft.fillRect(0, y, TftTheme::WIDTH, TftTheme::LIST_ROW_H,
                    TftTheme::BG_CANVAS);
      continue;
    }

    const bool focused = (idx == state.listIndex);
    const bool playing = (idx == state.activeIndex);
    const char* rawName = lookup ? lookup(idx) : "Track";
    char cleanName[28];
    truncateText(rawName, cleanName, 24);

    _tft.fillRect(0, y, TftTheme::WIDTH, TftTheme::LIST_ROW_H,
                  focused ? TftTheme::BG_WELL : TftTheme::BG_SURFACE);
    if (focused) {
      _tft.fillRect(0, y, 4, TftTheme::LIST_ROW_H, TftTheme::ACCENT);
    }

    _tft.setTextDatum(middle_left);
    _tft.setTextColor(playing ? TftTheme::ACCENT : TftTheme::INK_PRIMARY,
                      focused ? TftTheme::BG_WELL : TftTheme::BG_SURFACE);
    _tft.drawString(cleanName, 14, y + TftTheme::LIST_ROW_H / 2);

    _tft.drawFastHLine(0, y + TftTheme::LIST_ROW_H - 1, TftTheme::WIDTH,
                       TftTheme::HAIRLINE);
  }

  _tft.setTextDatum(middle_center);
  _tft.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _tft.drawString("Nhan: phat  |  Giu: quay lai", TftTheme::WIDTH / 2, 224);
}

void TftUi::drawUploadScreen(const SharedAppState& state) {
  _tft.fillScreen(TftTheme::BG_CANVAS);

  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(middle_left);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString("Dang tai len SD", 16, 28);
  _tft.drawFastHLine(0, 46, TftTheme::WIDTH, TftTheme::HAIRLINE);

  char cleanFile[32];
  truncateText(state.uploadFile, cleanFile, 24);

  _tft.setTextDatum(middle_center);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString(cleanFile, TftTheme::WIDTH / 2, 86);

  constexpr int bx = 20;
  constexpr int by = 118;
  constexpr int bw = 200;
  constexpr int bh = 6;
  const int fw = (bw * state.uploadPercent) / 100;
  _tft.fillRoundRect(bx, by, bw, bh, 3, TftTheme::HAIRLINE);
  if (fw > 0) {
    _tft.fillRoundRect(bx, by, fw, bh, 3, TftTheme::ACCENT);
  }

  char stats[32];
  std::snprintf(stats, sizeof(stats), "%u%%  |  %u KB/s", state.uploadPercent,
                state.uploadKbps);
  _tft.setTextColor(TftTheme::ACCENT, TftTheme::BG_CANVAS);
  _tft.drawString(stats, TftTheme::WIDTH / 2, 148);

  _tft.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _tft.drawString("Tam dung phat SD khi ghi tep", TftTheme::WIDTH / 2, 198);
}

void TftUi::drawQrScreen(const SharedAppState& state) {
  _tft.fillScreen(TftTheme::BG_CANVAS);

  // Header: "Quet QR" + mode indicator (Combo | WiFi | BT)
  _tft.setFont(&fonts::Font2);
  _tft.setTextDatum(middle_left);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString("Quet QR ket noi", 14, TftTheme::MENU_HEADER_H / 2);

  const char* qrTypeLabel = "Combo";
  if (state.qrMode == QR_WIFI_ONLY) qrTypeLabel = "WiFi";
  else if (state.qrMode == QR_BLUETOOTH_ONLY) qrTypeLabel = "BT";

  _tft.setTextDatum(middle_right);
  _tft.setTextColor(TftTheme::ACCENT, TftTheme::BG_CANVAS);
  _tft.drawString(qrTypeLabel, TftTheme::WIDTH - 14,
                  TftTheme::MENU_HEADER_H / 2);
  _tft.drawFastHLine(0, TftTheme::MENU_HEADER_H, TftTheme::WIDTH,
                     TftTheme::HAIRLINE);

  // Build QR payload matching QrConnectionParser in the Flutter app
  char payload[160];
  char infoLine[40];
  if (state.qrMode == QR_WIFI_ONLY) {
    std::snprintf(payload, sizeof(payload), "WIFI:T:WPA;S:%s;P:%s;;",
                  state.wifiSsid, state.wifiPass);
    std::snprintf(infoLine, sizeof(infoLine), "WiFi: %s", state.wifiSsid);
  } else if (state.qrMode == QR_BLUETOOTH_ONLY) {
    std::snprintf(payload, sizeof(payload), "BT:NAME=%s;MAC=%s;PIN=0000",
                  state.btName, state.btMac);
    std::snprintf(infoLine, sizeof(infoLine), "BT: %s", state.btName);
  } else {
    std::snprintf(payload, sizeof(payload),
                  "ESP32AUDIO:SSID=%s;PASS=%s;HOST=%s;BT_NAME=%s;BT_MAC=%s",
                  state.wifiSsid, state.wifiPass, state.espIp, state.btName,
                  state.btMac);
    std::snprintf(infoLine, sizeof(infoLine), "%s | %s", state.wifiSsid,
                  state.espIp);
  }

  // Generate QR Version 6 (41x41 modules, scale=3 -> 123x123 inside 144x144 quiet zone)
  QRCode qrcode;
  uint8_t qrcodeData[qrcode_getBufferSize(6)];
  qrcode_initText(&qrcode, qrcodeData, 6, ECC_LOW, payload);

  constexpr int kScale = 3;
  const int qrPx = qrcode.size * kScale;
  const int boxSize = qrPx + 16;
  const int boxX = (TftTheme::WIDTH - boxSize) / 2;
  const int boxY = 42;
  const int qrX = boxX + 8;
  const int qrY = boxY + 8;

  _tft.fillRoundRect(boxX, boxY, boxSize, boxSize, 8, 0xFFFF);
  _tft.drawRoundRect(boxX, boxY, boxSize, boxSize, 8, TftTheme::HAIRLINE);

  for (uint8_t y = 0; y < qrcode.size; ++y) {
    for (uint8_t x = 0; x < qrcode.size; ++x) {
      if (qrcode_getModule(&qrcode, x, y)) {
        _tft.fillRect(qrX + x * kScale, qrY + y * kScale, kScale, kScale,
                      0x0000);
      }
    }
  }

  char cleanInfo[36];
  truncateText(infoLine, cleanInfo, 30);
  _tft.setTextDatum(middle_center);
  _tft.setTextColor(TftTheme::INK_PRIMARY, TftTheme::BG_CANVAS);
  _tft.drawString(cleanInfo, TftTheme::WIDTH / 2, 198);

  _tft.setTextColor(TftTheme::INK_MUTED, TftTheme::BG_CANVAS);
  _tft.drawString("Xoay: doi QR  |  Nhan: dong", TftTheme::WIDTH / 2, 224);
}

const char* TftUi::sourceLabel(AudioSource src) {
  switch (src) {
    case SRC_SD:
      return "The SD";
    case SRC_RADIO:
      return "Radio";
    case SRC_BLUETOOTH:
      return "Bluetooth";
  }
  return "Audio";
}

void TftUi::truncateText(const char* src, char* dst, size_t maxChars) {
  if (!src || maxChars == 0) {
    if (dst) dst[0] = '\0';
    return;
  }
  const size_t len = std::strlen(src);
  if (len <= maxChars) {
    std::strcpy(dst, src);
    return;
  }
  if (maxChars > 3) {
    std::memcpy(dst, src, maxChars - 3);
    dst[maxChars - 3] = '.';
    dst[maxChars - 2] = '.';
    dst[maxChars - 1] = '.';
    dst[maxChars] = '\0';
  } else {
    std::memcpy(dst, src, maxChars);
    dst[maxChars] = '\0';
  }
}
