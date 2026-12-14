#pragma once

#include <stdint.h>

enum AudioSource : uint8_t {
  SRC_SD = 0,
  SRC_RADIO = 1,
  SRC_BLUETOOTH = 2,
};

enum PlaybackState : uint8_t {
  PB_PLAYING = 0,
  PB_PAUSED = 1,
  PB_STOPPED = 2,
  PB_BUFFERING = 3,
  PB_UPLOADING = 4,
};

enum TftScreenMode : uint8_t {
  SCREEN_NOW_PLAYING = 0,
  SCREEN_SOURCE_MENU = 1,
  SCREEN_ITEM_LIST = 2,
  SCREEN_UPLOAD = 3,
  SCREEN_QR_CONNECT = 4,
};

enum QrDisplayMode : uint8_t {
  QR_COMBINED = 0,
  QR_WIFI_ONLY = 1,
  QR_BLUETOOTH_ONLY = 2,
};

// Bitmask for partial dirty-region redraws (prevents audio underruns)
enum DirtyFlags : uint16_t {
  DIRTY_NONE     = 0,
  DIRTY_TOP_BAR  = 1 << 0,
  DIRTY_DIAL     = 1 << 1,
  DIRTY_TITLE    = 1 << 2,
  DIRTY_VOLUME   = 1 << 3,
  DIRTY_MENU     = 1 << 4,
  DIRTY_LIST     = 1 << 5,
  DIRTY_UPLOAD   = 1 << 6,
  DIRTY_QR       = 1 << 7,
  DIRTY_FULL     = 0xFFFF,
};

enum CommandType : uint8_t {
  CMD_NONE = 0,
  CMD_TOGGLE_PLAY_PAUSE,
  CMD_PLAY,
  CMD_PAUSE,
  CMD_STOP,
  CMD_SET_SOURCE,
  CMD_NEXT_ITEM,
  CMD_PREV_ITEM,
  CMD_SELECT_INDEX,
  CMD_PLAY_TRACK_NAME,
  CMD_PLAY_RADIO_URL,
  CMD_VOLUME_DELTA,
  CMD_SET_VOLUME,
  CMD_MUTE,
  CMD_UPLOAD_BEGIN,
  CMD_UPLOAD_END,
  CMD_WIFI_CONFIG,
};

struct ControlCommand {
  CommandType type;
  int32_t value;
  uint32_t enqueuedAtMs;
  char arg[96];
  char arg2[64];
};

struct SharedAppState {
  AudioSource source;
  PlaybackState playback;
  TftScreenMode screen;
  QrDisplayMode qrMode;

  uint8_t volume;         // 0..100
  bool muted;
  bool wifiConnected;
  bool apModeActive;
  int8_t wifiRssi;        // dBm
  char wifiSsid[33];
  char wifiPass[33];
  char espIp[20];
  bool btConnected;
  char btName[32];
  char btMac[20];

  char title[64];
  char subtitle[64];

  // Menu & List navigation cursors
  uint8_t menuIndex;      // 0..4
  uint8_t listIndex;      // Focused row
  uint8_t activeIndex;    // Currently playing index
  uint8_t itemCount;

  // Upload state (Section 7.3)
  bool uploadActive;
  char uploadFile[64];
  uint8_t uploadPercent;  // 0..100
  uint16_t uploadKbps;

  // Storage & Section 11 Evaluation Metrics
  float sdUsedMb;
  float sdTotalMb;
  uint16_t freeHeapKb;
  uint16_t minFreeHeapKb;
  uint16_t largestBlockKb;
  uint32_t underrunCount;
  uint16_t lastCmdLatencyMs;
  uint16_t lastUploadKbps;

  uint16_t dirtyFlags;
};
