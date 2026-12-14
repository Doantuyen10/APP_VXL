#include <Arduino.h>
#include <LittleFS.h>
#include <Preferences.h>
#include <SD.h>
#include <SPI.h>
#include <WiFi.h>
#include <esp_heap_caps.h>
#include <esp_system.h>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>
#include <freertos/semphr.h>
#include <freertos/task.h>

#include <cstdio>
#include <cstring>

#include "app_state.h"
#include "pin_config.h"
#include "tft_ui.h"
#include "web_server_ui.h"

namespace {

SemaphoreHandle_t g_spiMutex = nullptr;
SemaphoreHandle_t g_stateMutex = nullptr;
QueueHandle_t g_cmdQueue = nullptr;

SharedAppState g_state;
TftUi g_tftUi;
WebServerUi g_webUi;
Preferences g_prefs;

volatile int8_t g_encDelta = 0;
volatile uint8_t g_lastAb = 0;

const char* kDemoTracks[] = {
    "Lofi_Dem_Mua.mp3",
    "Acoustic_Ca_Phe_Sang.mp3",
    "Test_Stereo_44kHz_PCM.wav",
    "Bien_Nho_Guitar_Moc.mp3",
    "Chillwave_Sunset_Drive.mp3",
};

const char* kDemoStations[] = {
    "Jazz FM",
    "VOV1 Thoi su",
    "VOV3 Am nhac",
    "Lofi Beats Radio",
    "Classic FM 128k",
};

const char* lookupItemName(uint8_t index) {
  if (g_state.source == SRC_RADIO) {
    if (index < 5) return kDemoStations[index];
  } else {
    if (index < 5) return kDemoTracks[index];
  }
  return "Unknown";
}

void IRAM_ATTR onEncoderEdge() {
  const uint8_t a = digitalRead(PIN_ENC_A);
  const uint8_t b = digitalRead(PIN_ENC_B);
  const uint8_t ab = (a << 1) | b;
  const uint8_t transition = (g_lastAb << 2) | ab;
  g_lastAb = ab;

  switch (transition) {
    case 0b0001:
    case 0b0111:
    case 0b1110:
    case 0b1000:
      g_encDelta++;
      break;
    case 0b0010:
    case 0b1011:
    case 0b1101:
    case 0b0100:
      g_encDelta--;
      break;
    default:
      break;
  }
}

void applySourceSwitchLocked(AudioSource nextSrc) {
  g_state.source = nextSrc;
  g_state.itemCount = (nextSrc == SRC_BLUETOOTH) ? 0 : 5;
  g_state.activeIndex = 0;
  g_state.listIndex = 0;

  // Mutual exclusion: Bluetooth mode turns on GPIO7 DPDT Relay (Section 7.4)
  digitalWrite(PIN_BT_RELAY, nextSrc == SRC_BLUETOOTH ? HIGH : LOW);
  g_state.btConnected = (nextSrc == SRC_BLUETOOTH);

  if (nextSrc == SRC_RADIO) {
    std::snprintf(g_state.title, sizeof(g_state.title), "%s", kDemoStations[0]);
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Dang phat | HTTP MP3");
  } else if (nextSrc == SRC_SD) {
    std::snprintf(g_state.title, sizeof(g_state.title), "Lofi Dem Mua");
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Dang phat | MP3 SD");
  } else {
    std::snprintf(g_state.title, sizeof(g_state.title), "%s", g_state.btName);
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Relay GPIO7 dang bat");
  }
  g_state.playback = PB_PLAYING;
  g_state.dirtyFlags = DIRTY_FULL;

  g_prefs.putUChar("source", static_cast<uint8_t>(nextSrc));
}

void refreshSubtitleLocked() {
  const char* st = (g_state.playback == PB_PLAYING)
                       ? "Dang phat"
                       : (g_state.playback == PB_PAUSED ? "Tam dung" : "Da dung");
  if (g_state.source == SRC_RADIO) {
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle), "%s | HTTP MP3",
                  st);
  } else if (g_state.source == SRC_SD) {
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle), "%s | MP3 SD", st);
  } else {
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Relay GPIO7 dang bat");
  }
}

void saveWifiAndReconnect(const char* ssid, const char* pass) {
  g_prefs.putString("wifi_ssid", ssid);
  g_prefs.putString("wifi_pass", pass);

  if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(50)) == pdTRUE) {
    std::snprintf(g_state.wifiSsid, sizeof(g_state.wifiSsid), "%s", ssid);
    std::snprintf(g_state.wifiPass, sizeof(g_state.wifiPass), "%s", pass);
    g_state.apModeActive = false;
    g_state.dirtyFlags |= DIRTY_TOP_BAR;
    xSemaphoreGive(g_stateMutex);
  }

  WiFi.mode(WIFI_STA);
  WiFi.begin(ssid, pass);
}

void processCommand(const ControlCommand& cmd) {
  if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(30)) != pdTRUE) return;

  switch (cmd.type) {
    case CMD_SET_SOURCE:
      applySourceSwitchLocked(static_cast<AudioSource>(cmd.value));
      break;
    case CMD_TOGGLE_PLAY_PAUSE:
      g_state.playback =
          (g_state.playback == PB_PLAYING) ? PB_PAUSED : PB_PLAYING;
      refreshSubtitleLocked();
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_TITLE);
      break;
    case CMD_PLAY:
      g_state.playback = PB_PLAYING;
      refreshSubtitleLocked();
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_TITLE);
      break;
    case CMD_PAUSE:
      g_state.playback = PB_PAUSED;
      refreshSubtitleLocked();
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_TITLE);
      break;
    case CMD_STOP:
      g_state.playback = PB_STOPPED;
      refreshSubtitleLocked();
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_TITLE);
      break;
    case CMD_SET_VOLUME:
      g_state.volume = static_cast<uint8_t>(constrain(cmd.value, 0, 100));
      g_state.muted = (g_state.volume == 0);
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_VOLUME);
      g_prefs.putUChar("volume", g_state.volume);
      break;
    case CMD_MUTE:
      g_state.muted = (cmd.value != 0);
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_VOLUME);
      break;
    case CMD_NEXT_ITEM:
      if (g_state.itemCount > 0) {
        g_state.activeIndex = (g_state.activeIndex + 1) % g_state.itemCount;
        std::snprintf(g_state.title, sizeof(g_state.title), "%s",
                      lookupItemName(g_state.activeIndex));
        g_state.playback = PB_PLAYING;
        refreshSubtitleLocked();
        g_state.dirtyFlags |= DIRTY_TITLE;
      }
      break;
    case CMD_PREV_ITEM:
      if (g_state.itemCount > 0) {
        g_state.activeIndex =
            (g_state.activeIndex + g_state.itemCount - 1) % g_state.itemCount;
        std::snprintf(g_state.title, sizeof(g_state.title), "%s",
                      lookupItemName(g_state.activeIndex));
        g_state.playback = PB_PLAYING;
        refreshSubtitleLocked();
        g_state.dirtyFlags |= DIRTY_TITLE;
      }
      break;
    case CMD_PLAY_TRACK_NAME:
      applySourceSwitchLocked(SRC_SD);
      std::snprintf(g_state.title, sizeof(g_state.title), "%s", cmd.arg);
      g_state.dirtyFlags = DIRTY_FULL;
      break;
    case CMD_PLAY_RADIO_URL:
      applySourceSwitchLocked(SRC_RADIO);
      std::snprintf(g_state.title, sizeof(g_state.title), "%s", cmd.arg2);
      g_state.dirtyFlags = DIRTY_FULL;
      break;
    case CMD_UPLOAD_BEGIN:
      if (g_state.source == SRC_SD && g_state.playback == PB_PLAYING) {
        g_state.playback = PB_PAUSED;
      }
      g_state.uploadActive = true;
      g_state.uploadPercent = 0;
      g_state.uploadKbps = 0;
      std::snprintf(g_state.uploadFile, sizeof(g_state.uploadFile), "%s",
                    cmd.arg);
      g_state.screen = SCREEN_UPLOAD;
      g_state.dirtyFlags = DIRTY_FULL;
      break;
    case CMD_UPLOAD_END:
      g_state.uploadActive = false;
      g_state.screen = SCREEN_NOW_PLAYING;
      g_state.dirtyFlags = DIRTY_FULL;
      break;
    case CMD_WIFI_CONFIG:
      xSemaphoreGive(g_stateMutex);
      saveWifiAndReconnect(cmd.arg, cmd.arg2);
      return;
    default:
      break;
  }

  g_state.lastCmdLatencyMs =
      static_cast<uint16_t>(millis() - cmd.enqueuedAtMs);
  xSemaphoreGive(g_stateMutex);
}

// audio_task: High priority (3), 8 KB stack (Section 7)
// Coordinates playback pipeline, I2S DMA buffer feeding, and command queue.
void audioTask(void* /*pvParameters*/) {
  uint32_t lastDiagMs = 0;
  ControlCommand cmd{};

  for (;;) {
    while (xQueueReceive(g_cmdQueue, &cmd, 0) == pdTRUE) {
      processCommand(cmd);
    }

    const uint32_t now = millis();
    if (now - lastDiagMs >= 1000) {
      lastDiagMs = now;
      if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(10)) == pdTRUE) {
        g_state.freeHeapKb =
            static_cast<uint16_t>(esp_get_free_heap_size() / 1024);
        g_state.minFreeHeapKb =
            static_cast<uint16_t>(esp_get_minimum_free_heap_size() / 1024);
        g_state.largestBlockKb = static_cast<uint16_t>(
            heap_caps_get_largest_free_block(MALLOC_CAP_8BIT) / 1024);
        xSemaphoreGive(g_stateMutex);
      }
    }

    // Audio decoder + I2S PCM frame loop plugs in here (arduino-audio-tools / libhelix)
    vTaskDelay(pdMS_TO_TICKS(10));
  }
}

void handleEncoderStep(int8_t step) {
  if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(20)) != pdTRUE) return;

  if (g_state.screen == SCREEN_NOW_PLAYING) {
    const int nextVol = constrain(static_cast<int>(g_state.volume) + step * 5, 0, 100);
    ControlCommand cmd{};
    cmd.type = CMD_SET_VOLUME;
    cmd.value = nextVol;
    cmd.enqueuedAtMs = millis();
    xQueueSend(g_cmdQueue, &cmd, 0);
  } else if (g_state.screen == SCREEN_SOURCE_MENU) {
    const int nextIdx = (static_cast<int>(g_state.menuIndex) + (step > 0 ? 1 : 4)) % 5;
    g_state.menuIndex = static_cast<uint8_t>(nextIdx);
    g_state.dirtyFlags |= DIRTY_MENU;
  } else if (g_state.screen == SCREEN_ITEM_LIST && g_state.itemCount > 0) {
    const int n = g_state.itemCount;
    const int nextIdx = (static_cast<int>(g_state.listIndex) + (step > 0 ? 1 : n - 1)) % n;
    g_state.listIndex = static_cast<uint8_t>(nextIdx);
    g_state.dirtyFlags |= DIRTY_LIST;
  } else if (g_state.screen == SCREEN_QR_CONNECT) {
    const int nextQr = (static_cast<int>(g_state.qrMode) + (step > 0 ? 1 : 2)) % 3;
    g_state.qrMode = static_cast<QrDisplayMode>(nextQr);
    g_state.dirtyFlags |= DIRTY_QR;
  }

  xSemaphoreGive(g_stateMutex);
}

void handleEncoderButton(bool longPress) {
  if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(20)) != pdTRUE) return;

  if (longPress) {
    g_state.screen = (g_state.screen == SCREEN_NOW_PLAYING)
                         ? SCREEN_SOURCE_MENU
                         : SCREEN_NOW_PLAYING;
    g_state.dirtyFlags = DIRTY_FULL;
  } else {
    if (g_state.screen == SCREEN_NOW_PLAYING) {
      ControlCommand cmd{};
      cmd.type = CMD_TOGGLE_PLAY_PAUSE;
      cmd.enqueuedAtMs = millis();
      xQueueSend(g_cmdQueue, &cmd, 0);
    } else if (g_state.screen == SCREEN_SOURCE_MENU) {
      if (g_state.menuIndex < 3) {
        ControlCommand cmd{};
        cmd.type = CMD_SET_SOURCE;
        cmd.value = g_state.menuIndex;
        cmd.enqueuedAtMs = millis();
        xQueueSend(g_cmdQueue, &cmd, 0);
        g_state.screen = SCREEN_NOW_PLAYING;
      } else if (g_state.menuIndex == 3) {
        g_state.screen = SCREEN_ITEM_LIST;
      } else {
        g_state.screen = SCREEN_QR_CONNECT;
      }
      g_state.dirtyFlags = DIRTY_FULL;
    } else if (g_state.screen == SCREEN_ITEM_LIST && g_state.itemCount > 0) {
      g_state.activeIndex = g_state.listIndex;
      std::snprintf(g_state.title, sizeof(g_state.title), "%s",
                    lookupItemName(g_state.activeIndex));
      g_state.playback = PB_PLAYING;
      g_state.screen = SCREEN_NOW_PLAYING;
      g_state.dirtyFlags = DIRTY_FULL;
    } else if (g_state.screen == SCREEN_QR_CONNECT) {
      g_state.screen = SCREEN_NOW_PLAYING;
      g_state.dirtyFlags = DIRTY_FULL;
    }
  }

  xSemaphoreGive(g_stateMutex);
}

// display_task: Medium priority (2), 4 KB stack (Section 7)
void displayTask(void* /*pvParameters*/) {
  bool btnLast = HIGH;
  uint32_t btnDownMs = 0;
  bool longHandled = false;

  for (;;) {
    const int8_t delta = g_encDelta;
    if (delta != 0) {
      g_encDelta = 0;
      handleEncoderStep(delta > 0 ? 1 : -1);
    }

    const bool btnNow = digitalRead(PIN_ENC_SW);
    const uint32_t now = millis();
    if (btnLast == HIGH && btnNow == LOW) {
      btnDownMs = now;
      longHandled = false;
    } else if (btnNow == LOW && !longHandled && (now - btnDownMs) >= 700) {
      longHandled = true;
      handleEncoderButton(true);
    } else if (btnLast == LOW && btnNow == HIGH) {
      if (!longHandled && (now - btnDownMs) >= 35) {
        handleEncoderButton(false);
      }
    }
    btnLast = btnNow;

    SharedAppState snapshot{};
    if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(10)) == pdTRUE) {
      snapshot = g_state;
      g_state.dirtyFlags = DIRTY_NONE;
      xSemaphoreGive(g_stateMutex);
    }

    if (snapshot.dirtyFlags != DIRTY_NONE) {
      g_tftUi.render(snapshot, lookupItemName);
    }

    vTaskDelay(pdMS_TO_TICKS(30));
  }
}

// web_task: Low priority (1), 6 KB stack (Section 7)
void webTask(void* /*pvParameters*/) {
  uint32_t lastWifiCheck = 0;

  for (;;) {
    g_webUi.handleClient();

    const uint32_t now = millis();
    if (now - lastWifiCheck >= 2000) {
      lastWifiCheck = now;
      if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(10)) == pdTRUE) {
        const bool connected = (WiFi.status() == WL_CONNECTED);
        if (connected != g_state.wifiConnected) {
          g_state.wifiConnected = connected;
          g_state.dirtyFlags |= DIRTY_TOP_BAR;
        }
        if (connected) {
          g_state.wifiRssi = static_cast<int8_t>(WiFi.RSSI());
          std::snprintf(g_state.espIp, sizeof(g_state.espIp), "%s",
                        WiFi.localIP().toString().c_str());
        }
        xSemaphoreGive(g_stateMutex);
      }
    }

    vTaskDelay(pdMS_TO_TICKS(15));
  }
}

void initWifiOrApFallback() {
  const String savedSsid = g_prefs.getString("wifi_ssid", "ESP32_Audio_Home");
  const String savedPass = g_prefs.getString("wifi_pass", "12345678");

  std::snprintf(g_state.wifiSsid, sizeof(g_state.wifiSsid), "%s",
                savedSsid.c_str());
  std::snprintf(g_state.wifiPass, sizeof(g_state.wifiPass), "%s",
                savedPass.c_str());

  WiFi.mode(WIFI_STA);
  WiFi.begin(savedSsid.c_str(), savedPass.c_str());

  const uint32_t start = millis();
  while (WiFi.status() != WL_CONNECTED && (millis() - start) < 8000) {
    delay(250);
  }

  if (WiFi.status() == WL_CONNECTED) {
    g_state.wifiConnected = true;
    g_state.apModeActive = false;
    g_state.wifiRssi = static_cast<int8_t>(WiFi.RSSI());
    std::snprintf(g_state.espIp, sizeof(g_state.espIp), "%s",
                  WiFi.localIP().toString().c_str());
  } else {
    // Section 2.6: Access Point fallback for WiFi configuration
    WiFi.mode(WIFI_AP);
    WiFi.softAP("ESP32-C3-Audio-Setup", "12345678");
    g_state.wifiConnected = false;
    g_state.apModeActive = true;
    std::snprintf(g_state.wifiSsid, sizeof(g_state.wifiSsid),
                  "ESP32-C3-Audio-Setup");
    std::snprintf(g_state.wifiPass, sizeof(g_state.wifiPass), "12345678");
    std::snprintf(g_state.espIp, sizeof(g_state.espIp), "192.168.4.1");
    g_state.screen = SCREEN_QR_CONNECT;
    g_state.qrMode = QR_WIFI_ONLY;
  }
}

} // namespace

void setup() {
  Serial.begin(115200);

  pinMode(PIN_BT_RELAY, OUTPUT);
  digitalWrite(PIN_BT_RELAY, LOW);

  pinMode(PIN_SD_CS, OUTPUT);
  digitalWrite(PIN_SD_CS, HIGH);

  pinMode(PIN_ENC_A, INPUT_PULLUP);
  pinMode(PIN_ENC_B, INPUT_PULLUP);
  pinMode(PIN_ENC_SW, INPUT_PULLUP);
  g_lastAb = (digitalRead(PIN_ENC_A) << 1) | digitalRead(PIN_ENC_B);
  attachInterrupt(digitalPinToInterrupt(PIN_ENC_A), onEncoderEdge, CHANGE);
  attachInterrupt(digitalPinToInterrupt(PIN_ENC_B), onEncoderEdge, CHANGE);

  g_spiMutex = xSemaphoreCreateMutex();
  g_stateMutex = xSemaphoreCreateMutex();
  g_cmdQueue = xQueueCreate(16, sizeof(ControlCommand));

  LittleFS.begin(true);
  g_prefs.begin("esp32_audio", false);

  std::memset(&g_state, 0, sizeof(g_state));
  g_state.qrMode = QR_COMBINED;
  g_state.screen = SCREEN_NOW_PLAYING;

  SPI.begin(PIN_SPI_SCK, PIN_SPI_MISO, PIN_SPI_MOSI);
  if (SD.begin(PIN_SD_CS, SPI)) {
    g_state.sdTotalMb = static_cast<float>(SD.totalBytes()) / (1024.0f * 1024.0f);
    g_state.sdUsedMb = static_cast<float>(SD.usedBytes()) / (1024.0f * 1024.0f);
  } else {
    g_state.sdTotalMb = 15200.0f;
    g_state.sdUsedMb = 428.5f;
  }

  g_state.volume = g_prefs.getUChar("volume", 65);
  const uint8_t savedSrc = g_prefs.getUChar("source", SRC_RADIO);
  std::snprintf(g_state.btName, sizeof(g_state.btName), "ESP32-C3-BT-Audio");
  std::snprintf(g_state.btMac, sizeof(g_state.btMac), "A4:C1:38:9F:22:01");

  initWifiOrApFallback();
  applySourceSwitchLocked(static_cast<AudioSource>(savedSrc % 3));

  g_tftUi.begin(g_spiMutex);
  g_tftUi.render(g_state, lookupItemName);

  g_webUi.begin(g_stateMutex, g_spiMutex, g_cmdQueue, &g_state);

  // 3 FreeRTOS tasks matching Section 7 of project specification
  xTaskCreate(audioTask, "audio_task", 8192, nullptr, 3, nullptr);
  xTaskCreate(displayTask, "display_task", 4096, nullptr, 2, nullptr);
  xTaskCreate(webTask, "web_task", 6144, nullptr, 1, nullptr);
}

void loop() {
  vTaskDelay(pdMS_TO_TICKS(1000));
}
