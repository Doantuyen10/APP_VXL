#include <Arduino.h>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>
#include <freertos/semphr.h>
#include <freertos/task.h>

#include <cstdio>
#include <cstring>

#include "app_state.h"
#include "pin_config.h"
#include "tft_ui.h"

namespace {

SemaphoreHandle_t g_spiMutex = nullptr;
SemaphoreHandle_t g_stateMutex = nullptr;
QueueHandle_t g_cmdQueue = nullptr;

SharedAppState g_state;
TftUi g_tftUi;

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

  // Standard quadrature state transition lookup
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

void applySourceSwitch(AudioSource nextSrc) {
  g_state.source = nextSrc;
  g_state.itemCount = (nextSrc == SRC_BLUETOOTH) ? 0 : 5;
  g_state.activeIndex = 0;
  g_state.listIndex = 0;

  // Mutual exclusion: Bluetooth mode turns on GPIO7 DPDT Relay
  digitalWrite(PIN_BT_RELAY, nextSrc == SRC_BLUETOOTH ? HIGH : LOW);

  if (nextSrc == SRC_RADIO) {
    std::snprintf(g_state.title, sizeof(g_state.title), "%s", kDemoStations[0]);
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Dang phat | HTTP MP3");
  } else if (nextSrc == SRC_SD) {
    std::snprintf(g_state.title, sizeof(g_state.title), "Lofi Dem Mua");
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Dang phat | MP3 SD");
  } else {
    std::snprintf(g_state.title, sizeof(g_state.title), "ESP32-C3-BT-Audio");
    std::snprintf(g_state.subtitle, sizeof(g_state.subtitle),
                  "Relay GPIO7 dang bat");
  }
  g_state.playback = PB_PLAYING;
  g_state.dirtyFlags = DIRTY_FULL;
}

void handleEncoderStep(int8_t step) {
  if (xSemaphoreTake(g_stateMutex, pdMS_TO_TICKS(20)) != pdTRUE) return;

  if (g_state.screen == SCREEN_NOW_PLAYING) {
    const int nextVol = constrain(static_cast<int>(g_state.volume) + step * 5, 0, 100);
    g_state.volume = static_cast<uint8_t>(nextVol);
    g_state.muted = (g_state.volume == 0);
    g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_VOLUME);

    const ControlCommand cmd{CMD_SET_VOLUME, g_state.volume};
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
      g_state.playback =
          (g_state.playback == PB_PLAYING) ? PB_PAUSED : PB_PLAYING;
      std::snprintf(g_state.subtitle, sizeof(g_state.subtitle), "%s | %s",
                    g_state.playback == PB_PLAYING ? "Dang phat" : "Tam dung",
                    g_state.source == SRC_RADIO ? "HTTP MP3" : "MP3 SD");
      g_state.dirtyFlags |= (DIRTY_DIAL | DIRTY_TITLE);
      const ControlCommand cmd{CMD_TOGGLE_PLAY_PAUSE, 0};
      xQueueSend(g_cmdQueue, &cmd, 0);
    } else if (g_state.screen == SCREEN_SOURCE_MENU) {
      if (g_state.menuIndex < 3) {
        applySourceSwitch(static_cast<AudioSource>(g_state.menuIndex));
        g_state.screen = SCREEN_NOW_PLAYING;
      } else if (g_state.menuIndex == 3) {
        g_state.screen = SCREEN_ITEM_LIST;
      } else {
        g_state.screen = SCREEN_QR_CONNECT;
      }
      g_state.dirtyFlags = DIRTY_FULL;
    } else if (g_state.screen == SCREEN_QR_CONNECT) {
      g_state.screen = SCREEN_NOW_PLAYING;
      g_state.dirtyFlags = DIRTY_FULL;
    } else if (g_state.screen == SCREEN_ITEM_LIST && g_state.itemCount > 0) {
      g_state.activeIndex = g_state.listIndex;
      std::snprintf(g_state.title, sizeof(g_state.title), "%s",
                    lookupItemName(g_state.activeIndex));
      g_state.playback = PB_PLAYING;
      g_state.screen = SCREEN_NOW_PLAYING;
      g_state.dirtyFlags = DIRTY_FULL;
    }
  }

  xSemaphoreGive(g_stateMutex);
}

// display_task: Medium priority, 4 KB stack (Section 7)
void displayTask(void* /*pvParameters*/) {
  bool btnLast = HIGH;
  uint32_t btnDownMs = 0;
  bool longHandled = false;

  for (;;) {
    // 1. Drain KY-040 rotary encoder steps
    const int8_t delta = g_encDelta;
    if (delta != 0) {
      g_encDelta = 0;
      handleEncoderStep(delta > 0 ? 1 : -1);
    }

    // 2. Software-debounced short / long press on GPIO9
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

    // 3. Partial redraw only when dirtyFlags != 0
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

} // namespace

void setup() {
  Serial.begin(115200);

  pinMode(PIN_BT_RELAY, OUTPUT);
  digitalWrite(PIN_BT_RELAY, LOW);

  // Pull-up SD CS before SPI init so MicroSD stays deselected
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

  std::memset(&g_state, 0, sizeof(g_state));
  g_state.volume = 65;
  g_state.wifiConnected = true;
  g_state.wifiRssi = -54;
  std::snprintf(g_state.wifiSsid, sizeof(g_state.wifiSsid), "ESP32_Audio_Home");
  std::snprintf(g_state.wifiPass, sizeof(g_state.wifiPass), "12345678");
  std::snprintf(g_state.espIp, sizeof(g_state.espIp), "192.168.1.50");
  std::snprintf(g_state.btName, sizeof(g_state.btName), "ESP32-C3-BT-Audio");
  std::snprintf(g_state.btMac, sizeof(g_state.btMac), "A4:C1:38:9F:22:01");
  g_state.qrMode = QR_COMBINED;
  g_state.screen = SCREEN_NOW_PLAYING;
  applySourceSwitch(SRC_RADIO);

  g_tftUi.begin(g_spiMutex);
  g_tftUi.render(g_state, lookupItemName);

  // Display task at priority 2 (below audio_task), 4 KB stack
  xTaskCreate(displayTask, "display_task", 4096, nullptr, 2, nullptr);
}

void loop() {
  vTaskDelay(pdMS_TO_TICKS(1000));
}
