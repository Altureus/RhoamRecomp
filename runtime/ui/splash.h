// The start screen's background (runtime/ui/splash.mm): the player's own picture, splash.jpg / splash.png in the data
// folder (or a screenshot or the latest save's, as Settings say), else Rhoam's art (a forest clearing with the
// icon's sword in a stone, drawn, the grass moving). The boot picture, while the game starts, has Rhoam's own
// picture instead of the art (default_splash.jpg, shipped beside the executable: a blurred, green-tinted field).
// Configuration's Home banner plays the player's own video instead, when there is one (splash.mp4 / .webm / .mkv /
// .mov in the data folder: runtime/splash_video.h), silent and looping.
#pragma once
#include "imgui.h"

void splash_load(void);    // after the ImGui renderer backend is up
void splash_load_boot(void);  // the same for the boot picture: Rhoam's own picture where the art would be
void splash_unload(void);  // before it shuts down
void splash_draw(ImDrawList *dl, ImVec2 size, float time);
// The same in a rectangle at pos (Configuration's Home banner), its corners rounded over the colour behind it
void splash_draw_rect(ImDrawList *dl, ImVec2 pos, ImVec2 size, float time, float rounding, ImU32 behind);
bool splash_is_user(void);  // the player's picture is shown (not Rhoam's own picture or art)
// The width over the height of what splash_draw_rect shows of the player's own - their video, else their picture
// (0: Rhoam's drawn art): the Home banner takes that shape
float splash_user_aspect(void);
