#pragma once

#include <WebServer.h>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>
#include <freertos/semphr.h>

#include "app_state.h"

struct RadioEntry {
  char id[24];
  char name[48];
  char url[128];
  char genre[32];
  bool isCustom;
};

struct TrackEntry {
  char id[24];
  char title[48];
  char fileName[64];
  uint32_t sizeBytes;
  char format[8];
};

class WebServerUi {
 public:
  WebServerUi() : _server(80) {}

  void begin(SemaphoreHandle_t stateMutex, SemaphoreHandle_t spiMutex,
             QueueHandle_t cmdQueue, SharedAppState* sharedState);
  void handleClient();

 private:
  WebServer _server;
  SemaphoreHandle_t _stateMutex = nullptr;
  SemaphoreHandle_t _spiMutex = nullptr;
  QueueHandle_t _cmdQueue = nullptr;
  SharedAppState* _state = nullptr;

  bool _uploadInProgress = false;
  bool _uploadAborted = false;
  char _uploadPath[72]{};
  uint32_t _uploadStartMs = 0;
  uint32_t _uploadBytes = 0;
  uint32_t _uploadTotalExpected = 0;

  void sendCorsHeaders();
  void handleOptions();
  void handleRoot();
  void handleStatus();
  void handleCommand();
  void handleGetTracks();
  void handleDeleteTrack();
  void handleUploadFinish();
  void handleUploadChunk();
  void handleGetRadio();
  void handleAddRadio();
  void handleDeleteRadio();
  void handleWifiConfig();

  void enqueueCmd(CommandType type, int32_t val = 0, const char* arg = nullptr,
                  const char* arg2 = nullptr);
  static AudioSource parseSourceStr(const char* raw);
};
