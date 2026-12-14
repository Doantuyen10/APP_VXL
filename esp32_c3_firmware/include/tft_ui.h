#pragma once

#include <cstddef>
#include <LovyanGFX.hpp>
#include <freertos/FreeRTOS.h>
#include <freertos/semphr.h>

#include "app_state.h"
#include "pin_config.h"
#include "tft_theme.h"

class LGFX_ST7789_C3 : public lgfx::LGFX_Device {
 public:
  LGFX_ST7789_C3() {
    {
      auto cfg = _bus_instance.config();
      cfg.spi_host = SPI2_HOST;
      cfg.spi_mode = 0;
      cfg.freq_write = 40000000;
      cfg.freq_read = 16000000;
      cfg.spi_3wire = false;
      cfg.use_lock = true;
      cfg.dma_channel = SPI_DMA_CH_AUTO;
      cfg.pin_sclk = PIN_SPI_SCK;
      cfg.pin_mosi = PIN_SPI_MOSI;
      cfg.pin_miso = PIN_SPI_MISO;
      cfg.pin_dc = PIN_TFT_DC;
      _bus_instance.config(cfg);
      _panel_instance.setBus(&_bus_instance);
    }

    {
      auto cfg = _panel_instance.config();
      cfg.pin_cs = PIN_TFT_CS;
      cfg.pin_rst = PIN_TFT_RST;
      cfg.pin_busy = -1;
      cfg.panel_width = TftTheme::WIDTH;
      cfg.panel_height = TftTheme::HEIGHT;
      cfg.offset_x = 0;
      cfg.offset_y = 0;
      cfg.offset_rotation = 0;
      cfg.dummy_read_pixel = 8;
      cfg.dummy_read_bits = 1;
      cfg.readable = false;
      cfg.invert = true;
      cfg.rgb_order = false;
      cfg.dlen_16bit = false;
      cfg.bus_shared = true; // Shared SPI2 with MicroSD
      _panel_instance.config(cfg);
    }

    setPanel(&_panel_instance);
  }

 private:
  lgfx::Panel_ST7789 _panel_instance;
  lgfx::Bus_SPI _bus_instance;
};

using ItemNameLookup = const char* (*)(uint8_t index);

class TftUi {
 public:
  TftUi() : _strip(&_tft) {}

  bool begin(SemaphoreHandle_t spiMutex);
  void render(const SharedAppState& state, ItemNameLookup lookup);

 private:
  LGFX_ST7789_C3 _tft;
  LGFX_Sprite _strip;
  SemaphoreHandle_t _spiMutex = nullptr;
  TftScreenMode _lastScreen = SCREEN_NOW_PLAYING;

  void drawNowPlaying(const SharedAppState& state, uint16_t dirty);
  void drawTopBar(const SharedAppState& state);
  void drawWifiIcon(int cx, int cy, bool connected, int8_t rssi);
  void drawBluetoothIcon(int cx, int cy);
  void drawAcousticDial(const SharedAppState& state);
  void drawTitleRegion(const SharedAppState& state);
  void drawVolumeFader(const SharedAppState& state);

  void drawSourceMenu(const SharedAppState& state);
  void drawItemList(const SharedAppState& state, ItemNameLookup lookup);
  void drawUploadScreen(const SharedAppState& state);
  void drawQrScreen(const SharedAppState& state);

  static const char* sourceLabel(AudioSource src);
  static void truncateText(const char* src, char* dst, size_t maxChars);
};
