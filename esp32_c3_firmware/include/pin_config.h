#pragma once

#include <stdint.h>

// ESP32-C3-DevKitM-1 Pinout (Section 6 of project specification)
// UART0 (GPIO20/21) stays reserved for USB-UART bridge.

// Shared SPI2 bus (Display ST7789 + MicroSD)
constexpr int PIN_SPI_SCK  = 4;
constexpr int PIN_SPI_MOSI = 6;
constexpr int PIN_SPI_MISO = 5;

constexpr int PIN_SD_CS    = 2;   // 10 kOhm pull-up
constexpr int PIN_TFT_CS   = 8;   // 10 kOhm pull-up
constexpr int PIN_TFT_DC   = 10;
constexpr int PIN_TFT_RST  = -1;  // Wired directly to board EN pin

// I2S Output -> MAX98357A
constexpr int PIN_I2S_BCLK = 0;
constexpr int PIN_I2S_LRC  = 1;
constexpr int PIN_I2S_DIN  = 3;

// KY-040 Rotary Encoder (requires USB CDC On Boot = Disabled)
constexpr int PIN_ENC_A    = 18;  // CLK
constexpr int PIN_ENC_B    = 19;  // DT
constexpr int PIN_ENC_SW   = 9;   // Shared with BOOT button (do not press on reset)

// Optional Bluetooth DPDT Relay & BT module power control
constexpr int PIN_BT_RELAY = 7;
