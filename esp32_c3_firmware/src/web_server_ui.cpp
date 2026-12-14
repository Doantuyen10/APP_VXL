#include "web_server_ui.h"

#include <Arduino.h>
#include <ArduinoJson.h>
#include <FS.h>
#include <LittleFS.h>
#include <SD.h>

#include <cctype>
#include <cstdio>
#include <cstring>

namespace {

bool endsWithCi(const char* str, const char* suffix) {
  if (!str || !suffix) return false;
  const size_t len = std::strlen(str);
  const size_t slen = std::strlen(suffix);
  if (len < slen) return false;
  for (size_t i = 0; i < slen; ++i) {
    if (std::tolower(static_cast<unsigned char>(str[len - slen + i])) !=
        std::tolower(static_cast<unsigned char>(suffix[i]))) {
      return false;
    }
  }
  return true;
}

// Lightweight fallback if SD card is not inserted during bench testing
const TrackEntry kFallbackTracks[] = {
    {"track_1", "Lofi Dem Mua", "Lofi_Dem_Mua.mp3", 3840120, "MP3"},
    {"track_2", "Acoustic Ca Phe Sang", "Acoustic_Ca_Phe_Sang.mp3", 4412900, "MP3"},
    {"track_3", "Test Stereo 44kHz PCM", "Test_Stereo_44kHz_PCM.wav", 8920440, "WAV"},
};

RadioEntry g_radios[12] = {
    {"radio_jazz_fm", "Jazz FM", "http://jazz.streamr.ru/jazz-64.mp3", "Jazz / Chill", false},
    {"radio_vov1", "VOV1 Thoi su", "http://media.kythuatvov.vn:8000/vov1", "Tin tuc VN", false},
    {"radio_vov3", "VOV3 Am nhac", "http://media.kythuatvov.vn:8000/vov3", "Nhac tre", false},
    {"radio_lofi", "Lofi Beats Radio", "http://stream.laut.fm/lofi", "Lofi / Study", false},
    {"radio_classic", "Classic FM 128k", "http://media-ice.musicradio.com/ClassicFMMP3", "Giao huong", false},
};
int g_radioCount = 5;

File g_uploadFile;

} // namespace

void WebServerUi::begin(SemaphoreHandle_t stateMutex,
                        SemaphoreHandle_t spiMutex, QueueHandle_t cmdQueue,
                        SharedAppState* sharedState) {
  _stateMutex = stateMutex;
  _spiMutex = spiMutex;
  _cmdQueue = cmdQueue;
  _state = sharedState;

  _server.on("/", HTTP_GET, [this]() { handleRoot(); });
  _server.on("/status", HTTP_GET, [this]() { handleStatus(); });
  _server.on("/cmd", HTTP_POST, [this]() { handleCommand(); });
  _server.on("/tracks", HTTP_GET, [this]() { handleGetTracks(); });
  _server.on("/tracks", HTTP_DELETE, [this]() { handleDeleteTrack(); });
  _server.on(
      "/upload", HTTP_POST, [this]() { handleUploadFinish(); },
      [this]() { handleUploadChunk(); });
  _server.on("/radio", HTTP_GET, [this]() { handleGetRadio(); });
  _server.on("/radio/add", HTTP_POST, [this]() { handleAddRadio(); });
  _server.on("/radio", HTTP_DELETE, [this]() { handleDeleteRadio(); });
  _server.on("/wifi/config", HTTP_POST, [this]() { handleWifiConfig(); });

  // CORS preflight support for Flutter Web & external browsers
  _server.onNotFound([this]() {
    if (_server.method() == HTTP_OPTIONS) {
      handleOptions();
    } else {
      sendCorsHeaders();
      _server.send(404, "application/json", "{\"error\":\"not_found\"}");
    }
  });

  _server.begin();
}

void WebServerUi::handleClient() {
  _server.handleClient();
}

void WebServerUi::sendCorsHeaders() {
  _server.sendHeader("Access-Control-Allow-Origin", "*");
  _server.sendHeader("Access-Control-Allow-Methods", "GET,POST,DELETE,OPTIONS");
  _server.sendHeader("Access-Control-Allow-Headers",
                     "Content-Type,X-File-Name");
}

void WebServerUi::handleOptions() {
  sendCorsHeaders();
  _server.send(204, "text/plain", "");
}

void WebServerUi::handleRoot() {
  sendCorsHeaders();
  if (LittleFS.exists("/index.html")) {
    File f = LittleFS.open("/index.html", "r");
    if (f) {
      _server.streamFile(f, "text/html");
      f.close();
      return;
    }
  }
  _server.send(200, "text/plain",
               "ESP32-C3 Audio Web Server (upload LittleFS data/index.html)");
}

void WebServerUi::handleStatus() {
  sendCorsHeaders();
  SharedAppState snap{};
  if (_stateMutex && xSemaphoreTake(_stateMutex, pdMS_TO_TICKS(20)) == pdTRUE) {
    snap = *_state;
    xSemaphoreGive(_stateMutex);
  }

  JsonDocument doc;
  doc["source"] = (snap.source == SRC_SD)
                      ? "sd"
                      : (snap.source == SRC_RADIO ? "radio" : "bt");

  const char* pbStr = "stopped";
  if (snap.playback == PB_PLAYING) pbStr = "playing";
  else if (snap.playback == PB_PAUSED) pbStr = "paused";
  else if (snap.playback == PB_BUFFERING) pbStr = "buffering";
  else if (snap.playback == PB_UPLOADING) pbStr = "uploading";
  doc["status"] = pbStr;

  doc["volume"] = snap.volume;
  doc["muted"] = snap.muted;
  doc["wifiConnected"] = snap.wifiConnected;
  doc["apModeActive"] = snap.apModeActive;
  doc["wifiSsid"] = snap.wifiSsid;
  doc["rssi"] = snap.wifiRssi;
  doc["espIp"] = snap.espIp;
  doc["title"] = snap.title;
  doc["subtitle"] = snap.subtitle;
  doc["btConnected"] = snap.btConnected;
  doc["btDeviceName"] = snap.btName;

  if (snap.source == SRC_RADIO && snap.activeIndex < g_radioCount) {
    doc["stationId"] = g_radios[snap.activeIndex].id;
  } else if (snap.source == SRC_SD) {
    char tid[24];
    std::snprintf(tid, sizeof(tid), "track_%u", snap.activeIndex + 1);
    doc["trackId"] = tid;
  }

  doc["sdUsedMb"] = snap.sdUsedMb;
  doc["sdTotalMb"] = snap.sdTotalMb;
  doc["freeHeapKb"] = snap.freeHeapKb;
  doc["minFreeHeapKb"] = snap.minFreeHeapKb;
  doc["largestBlockKb"] = snap.largestBlockKb;
  doc["underrunCount"] = snap.underrunCount;
  doc["lastCmdLatencyMs"] = snap.lastCmdLatencyMs;
  doc["lastUploadKbps"] = snap.lastUploadKbps;

  String out;
  serializeJson(doc, out);
  _server.send(200, "application/json", out);
}

void WebServerUi::handleCommand() {
  sendCorsHeaders();
  if (!_server.hasArg("plain")) {
    _server.send(400, "application/json", "{\"error\":\"missing_body\"}");
    return;
  }

  JsonDocument doc;
  if (deserializeJson(doc, _server.arg("plain"))) {
    _server.send(400, "application/json", "{\"error\":\"invalid_json\"}");
    return;
  }

  const char* cmd = doc["cmd"] | "";
  if (std::strcmp(cmd, "set_source") == 0) {
    enqueueCmd(CMD_SET_SOURCE, parseSourceStr(doc["source"] | "sd"));
  } else if (std::strcmp(cmd, "play") == 0) {
    enqueueCmd(CMD_PLAY);
  } else if (std::strcmp(cmd, "pause") == 0) {
    enqueueCmd(CMD_PAUSE);
  } else if (std::strcmp(cmd, "stop") == 0) {
    enqueueCmd(CMD_STOP);
  } else if (std::strcmp(cmd, "next") == 0) {
    enqueueCmd(CMD_NEXT_ITEM);
  } else if (std::strcmp(cmd, "prev") == 0) {
    enqueueCmd(CMD_PREV_ITEM);
  } else if (std::strcmp(cmd, "set_volume") == 0) {
    enqueueCmd(CMD_SET_VOLUME, doc["volume"] | 65);
  } else if (std::strcmp(cmd, "mute") == 0) {
    enqueueCmd(CMD_MUTE, (doc["muted"] | false) ? 1 : 0);
  } else if (std::strcmp(cmd, "play_track") == 0) {
    enqueueCmd(CMD_PLAY_TRACK_NAME, 0, doc["fileName"] | "");
  } else if (std::strcmp(cmd, "play_radio") == 0) {
    enqueueCmd(CMD_PLAY_RADIO_URL, 0, doc["url"] | "", doc["name"] | "Radio");
  }

  _server.send(200, "application/json", "{\"ok\":true}");
}

void WebServerUi::handleGetTracks() {
  sendCorsHeaders();
  JsonDocument doc;
  JsonArray arr = doc.to<JsonArray>();

  bool readFromSd = false;
  if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(100)) == pdTRUE) {
    File root = SD.open("/");
    if (root && root.isDirectory()) {
      readFromSd = true;
      File entry = root.openNextFile();
      int idx = 1;
      while (entry) {
        if (!entry.isDirectory()) {
          const char* name = entry.name();
          const bool isMp3 = endsWithCi(name, ".mp3");
          const bool isWav = endsWithCi(name, ".wav");
          if (isMp3 || isWav) {
            JsonObject obj = arr.add<JsonObject>();
            char tid[24];
            std::snprintf(tid, sizeof(tid), "track_%d", idx++);
            obj["id"] = tid;
            obj["fileName"] = name;
            obj["sizeBytes"] = static_cast<uint32_t>(entry.size());
            obj["format"] = isWav ? "WAV" : "MP3";
          }
        }
        entry.close();
        entry = root.openNextFile();
      }
      root.close();
    }
    xSemaphoreGive(_spiMutex);
  }

  if (!readFromSd) {
    for (const auto& t : kFallbackTracks) {
      JsonObject obj = arr.add<JsonObject>();
      obj["id"] = t.id;
      obj["title"] = t.title;
      obj["fileName"] = t.fileName;
      obj["sizeBytes"] = t.sizeBytes;
      obj["format"] = t.format;
    }
  }

  String out;
  serializeJson(doc, out);
  _server.send(200, "application/json", out);
}

void WebServerUi::handleDeleteTrack() {
  sendCorsHeaders();
  if (!_server.hasArg("name")) {
    _server.send(400, "application/json", "{\"error\":\"missing_name\"}");
    return;
  }
  String name = _server.arg("name");
  if (!name.startsWith("/")) name = "/" + name;

  bool removed = false;
  if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(100)) == pdTRUE) {
    if (SD.exists(name)) {
      removed = SD.remove(name);
    }
    xSemaphoreGive(_spiMutex);
  }
  _server.send(removed ? 200 : 404, "application/json",
               removed ? "{\"ok\":true}" : "{\"error\":\"not_found\"}");
}

void WebServerUi::handleUploadFinish() {
  sendCorsHeaders();
  if (_uploadAborted) {
    _server.send(500, "application/json", "{\"error\":\"upload_failed\"}");
  } else {
    _server.send(200, "application/json", "{\"ok\":true}");
  }
}

void WebServerUi::handleUploadChunk() {
  HTTPUpload& upload = _server.upload();

  if (upload.status == UPLOAD_FILE_START) {
    _uploadAborted = false;
    _uploadInProgress = true;
    _uploadBytes = 0;
    _uploadStartMs = millis();
    _uploadTotalExpected = upload.totalSize;

    String fname = _server.hasArg("name") ? _server.arg("name") : upload.filename;
    if (!fname.startsWith("/")) fname = "/" + fname;
    std::snprintf(_uploadPath, sizeof(_uploadPath), "%s", fname.c_str());

    // Pause SD audio playback before writing (Section 7.3)
    enqueueCmd(CMD_UPLOAD_BEGIN, 0, fname.c_str());

    if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(200)) == pdTRUE) {
      g_uploadFile = SD.open(_uploadPath, FILE_WRITE);
      if (!g_uploadFile) _uploadAborted = true;
      xSemaphoreGive(_spiMutex);
    }
  } else if (upload.status == UPLOAD_FILE_WRITE) {
    if (!_uploadAborted && g_uploadFile && upload.currentSize > 0) {
      if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(200)) == pdTRUE) {
        const size_t written = g_uploadFile.write(upload.buf, upload.currentSize);
        if (written != upload.currentSize) _uploadAborted = true;
        xSemaphoreGive(_spiMutex);
      }
      _uploadBytes += upload.currentSize;
      const uint32_t elapsed = (millis() - _uploadStartMs) + 1;
      const uint16_t kbps = static_cast<uint16_t>((_uploadBytes / 1024.0f) / (elapsed / 1000.0f));
      const uint8_t pct = _uploadTotalExpected > 0
                              ? static_cast<uint8_t>((_uploadBytes * 100UL) / _uploadTotalExpected)
                              : 50;

      if (_stateMutex && xSemaphoreTake(_stateMutex, pdMS_TO_TICKS(10)) == pdTRUE) {
        _state->uploadPercent = pct > 100 ? 100 : pct;
        _state->uploadKbps = kbps;
        _state->lastUploadKbps = kbps;
        _state->dirtyFlags |= DIRTY_UPLOAD;
        xSemaphoreGive(_stateMutex);
      }
    }
  } else if (upload.status == UPLOAD_FILE_END ||
             upload.status == UPLOAD_FILE_ABORTED) {
    const bool aborted = (upload.status == UPLOAD_FILE_ABORTED) || _uploadAborted;
    if (_spiMutex && xSemaphoreTake(_spiMutex, pdMS_TO_TICKS(200)) == pdTRUE) {
      if (g_uploadFile) g_uploadFile.close();
      // Remove incomplete file on disconnect/abort (Section 9)
      if (aborted && SD.exists(_uploadPath)) {
        SD.remove(_uploadPath);
      }
      xSemaphoreGive(_spiMutex);
    }
    _uploadInProgress = false;
    enqueueCmd(CMD_UPLOAD_END);
  }
}

void WebServerUi::handleGetRadio() {
  sendCorsHeaders();
  JsonDocument doc;
  JsonArray arr = doc.to<JsonArray>();
  for (int i = 0; i < g_radioCount; ++i) {
    JsonObject obj = arr.add<JsonObject>();
    obj["id"] = g_radios[i].id;
    obj["name"] = g_radios[i].name;
    obj["url"] = g_radios[i].url;
    obj["genre"] = g_radios[i].genre;
    obj["isCustom"] = g_radios[i].isCustom;
  }
  String out;
  serializeJson(doc, out);
  _server.send(200, "application/json", out);
}

void WebServerUi::handleAddRadio() {
  sendCorsHeaders();
  if (!_server.hasArg("plain") || g_radioCount >= 12) {
    _server.send(400, "application/json", "{\"error\":\"cannot_add\"}");
    return;
  }
  JsonDocument doc;
  if (deserializeJson(doc, _server.arg("plain"))) {
    _server.send(400, "application/json", "{\"error\":\"invalid_json\"}");
    return;
  }
  RadioEntry& r = g_radios[g_radioCount++];
  std::snprintf(r.id, sizeof(r.id), "custom_%lu", static_cast<unsigned long>(millis()));
  std::snprintf(r.name, sizeof(r.name), "%s", doc["name"] | "Radio");
  std::snprintf(r.url, sizeof(r.url), "%s", doc["url"] | "");
  std::snprintf(r.genre, sizeof(r.genre), "%s", doc["genre"] | "Tong hop");
  r.isCustom = true;
  _server.send(200, "application/json", "{\"ok\":true}");
}

void WebServerUi::handleDeleteRadio() {
  sendCorsHeaders();
  const String id = _server.arg("id");
  for (int i = 0; i < g_radioCount; ++i) {
    if (id == g_radios[i].id && g_radios[i].isCustom) {
      for (int j = i; j < g_radioCount - 1; ++j) {
        g_radios[j] = g_radios[j + 1];
      }
      g_radioCount--;
      _server.send(200, "application/json", "{\"ok\":true}");
      return;
    }
  }
  _server.send(404, "application/json", "{\"error\":\"not_found\"}");
}

void WebServerUi::handleWifiConfig() {
  sendCorsHeaders();
  JsonDocument doc;
  if (!_server.hasArg("plain") || deserializeJson(doc, _server.arg("plain"))) {
    _server.send(400, "application/json", "{\"error\":\"invalid_json\"}");
    return;
  }
  enqueueCmd(CMD_WIFI_CONFIG, 0, doc["ssid"] | "", doc["password"] | "");
  _server.send(200, "application/json", "{\"ok\":true}");
}

void WebServerUi::enqueueCmd(CommandType type, int32_t val, const char* arg,
                             const char* arg2) {
  if (!_cmdQueue) return;
  ControlCommand cmd{};
  cmd.type = type;
  cmd.value = val;
  cmd.enqueuedAtMs = millis();
  if (arg) std::snprintf(cmd.arg, sizeof(cmd.arg), "%s", arg);
  if (arg2) std::snprintf(cmd.arg2, sizeof(cmd.arg2), "%s", arg2);
  xQueueSend(_cmdQueue, &cmd, 0);
}

AudioSource WebServerUi::parseSourceStr(const char* raw) {
  if (!raw) return SRC_SD;
  if (std::strcmp(raw, "radio") == 0) return SRC_RADIO;
  if (std::strcmp(raw, "bt") == 0 || std::strcmp(raw, "bluetooth") == 0) {
    return SRC_BLUETOOTH;
  }
  return SRC_SD;
}
