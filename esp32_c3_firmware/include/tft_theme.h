#pragma once

#include <stdint.h>

// Set to 1 if you ever want an inverted dark graphite variant;
// 0 = Architectural Silver & Graphite + Signal Vermilion (matches Flutter app).
#ifndef TFT_THEME_DARK
#define TFT_THEME_DARK 0
#endif

namespace TftTheme {

// Screen geometry
constexpr int WIDTH  = 240;
constexpr int HEIGHT = 240;

// RGB565 Palette matching Flutter AppColors (Gemini Frontend Design skill)
#if TFT_THEME_DARK
constexpr uint16_t BG_CANVAS   = 0x10A2; // #111317
constexpr uint16_t BG_SURFACE  = 0x18E3; // #181C20
constexpr uint16_t BG_WELL     = 0x2145; // #20282C
constexpr uint16_t HAIRLINE    = 0x31A7; // #30343B
constexpr uint16_t INK_PRIMARY = 0xF79E; // #F2F3F5
constexpr uint16_t INK_MUTED   = 0x9CF3; // #9CA3AF
#else
constexpr uint16_t BG_CANVAS   = 0xF79E; // #F2F3F5 Cool architectural silver
constexpr uint16_t BG_SURFACE  = 0xFFFF; // #FFFFFF Flat crisp platter / surface
constexpr uint16_t BG_WELL     = 0xE75D; // #E6E8EC Recessed control well
constexpr uint16_t HAIRLINE    = 0xDEFC; // #D8DCE3 1px structural divider
constexpr uint16_t INK_PRIMARY = 0x10A2; // #111317 Deep carbon ink
constexpr uint16_t INK_MUTED   = 0x52CC; // #525866 WCAG AA muted slate ink
#endif

// Deliberate Braun / Hi-Fi signal vermilion accent (#E6481F)
constexpr uint16_t ACCENT      = 0xE243;
constexpr uint16_t SEMANTIC_OK = 0x1407; // #15803D
constexpr uint16_t SEMANTIC_ERR= 0xB8E3; // #B91C1C

// Layout regions for 240 x 240 (zero nested card boxes)
constexpr int TOP_BAR_H        = 32;
constexpr int DIAL_CX          = 120;
constexpr int DIAL_CY          = 82;
constexpr int DIAL_OUTER_R     = 40;
constexpr int TITLE_Y          = 134;
constexpr int SUBTITLE_Y       = 158;
constexpr int VOLUME_DIV_Y     = 186;
constexpr int VOLUME_LABEL_Y   = 196;
constexpr int VOLUME_TRACK_X   = 16;
constexpr int VOLUME_TRACK_Y   = 222;
constexpr int VOLUME_TRACK_W   = 208;
constexpr int VOLUME_TRACK_H   = 4;

// List & Menu geometry (5 menu rows * 36px = 180px; fits cleanly in 240px)
constexpr int MENU_HEADER_H    = 32;
constexpr int MENU_ROW_H       = 36;
constexpr int LIST_HEADER_H    = 36;
constexpr int LIST_ROW_H       = 42;
constexpr int LIST_VISIBLE_ROWS= 4;
constexpr int FOOTER_Y         = 214;

// Sprite strip buffer (240 x 30 x 2 bytes = 14.4 KB, within 9.6-19.2 KB budget)
constexpr int STRIP_W          = 240;
constexpr int STRIP_H          = 30;

} // namespace TftTheme
