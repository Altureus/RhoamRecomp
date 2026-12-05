// Rhoam's UI look (ui_theme.h): SWMM+'s colours, fonts and controls, for Configuration and the in-game menu.
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <string>

#include "imgui.h"
#include "imgui_internal.h"

#include "i18n.h"
#include "option_rows.h"  // (ui_texture_rgba)
#include "ui_theme.h"

extern "C" {
#include "imageload.h"
#include "paths.h"
}

static bool exists(const char *p) {
    if (!p || !*p) return false;
    FILE *f = fopen(p, "rb");  // (a missing file is an assertion in ImGui, not a NULL return)
    if (!f) return false;
    fclose(f);
    return true;
}

static ImVec4 col(ImU32 c) { return ImGui::ColorConvertU32ToFloat4(c); }

bool ui_theme_fonts(ImFontAtlas *atlas, UiFonts *out, const ImWchar *ranges, float unit) {
    *out = UiFonts();
    // the face: SWMM+'s (Segoe UI on Windows; Noto Sans, which it ships, elsewhere when the system has it), else the
    // Fira Sans Rhoam ships
    char fira_med[1024] = "", fira_semi[1024] = "", fa[1024] = "";
    rt_resource("FiraSans-Medium.ttf", "third_party/fonts/FiraSans/FiraSans-Medium.ttf", fira_med, sizeof fira_med);
    rt_resource("FiraSans-SemiBold.ttf", "third_party/fonts/FiraSans/FiraSans-SemiBold.ttf", fira_semi, sizeof fira_semi);
    bool icons = rt_resource("fa-solid-900.ttf", "third_party/fonts/FontAwesome/fa-solid-900.ttf", fa, sizeof fa) &&
                 exists(fa);
    struct Face { const char *regular, *semibold, *bold; };
    const Face faces[] = {
        {"C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/seguisb.ttf", "C:/Windows/Fonts/segoeuib.ttf"},
        {"/usr/share/fonts/noto/NotoSans-Regular.ttf", "/usr/share/fonts/noto/NotoSans-SemiBold.ttf",
         "/usr/share/fonts/noto/NotoSans-Bold.ttf"},
        {"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf", "/usr/share/fonts/truetype/noto/NotoSans-SemiBold.ttf",
         "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"},
        {"/usr/share/fonts/google-noto/NotoSans-Regular.ttf", "/usr/share/fonts/google-noto/NotoSans-SemiBold.ttf",
         "/usr/share/fonts/google-noto/NotoSans-Bold.ttf"},
        {fira_med, fira_semi, fira_semi},
    };
    const char *test = getenv("RHOAM_UI_FONT");  // (test) another face for all three
    const Face *face = nullptr;
    Face test_face = {test, test, test};
    if (exists(test)) face = &test_face;
    for (const Face &f : faces)
        if (!face && exists(f.regular)) face = &f;
    if (!face) return false;
    if (unit < 1) unit = 1;
    if (unit > 3) unit = 3;  // (bigger outputs scale the 3x fonts up: a CJK fallback at 4x would not fit the atlas)
    static const ImWchar icon_ranges[] = {0xe000, 0xf8ff, 0};
    auto add = [&](const char *path, float size) -> ImFont * {
        if (!exists(path)) path = face->regular;
        ImFontConfig c;
        c.OversampleH = 2;
        ImFont *f = atlas->AddFontFromFileTTF(path, size, &c, ranges);
        if (!f) return nullptr;
        if (icons) {  // Font Awesome, merged: each icon as wide as the text is tall (they line up in the sidebar)
            ImFontConfig m;
            m.MergeMode = true;
            m.PixelSnapH = true;
            m.GlyphMinAdvanceX = size * 1.15f;
            m.GlyphOffset = ImVec2(0, size * 0.02f);
            atlas->AddFontFromFileTTF(fa, size * 0.86f, &m, icon_ranges);
        }
        ui_merge_fallback_font(atlas, size, &c);  // (the menu language's glyphs the face lacks)
        return f;
    };
    out->body = add(face->regular, 14 * unit);
    out->semibold = add(face->semibold, 14 * unit);
    out->bold = add(face->bold, 20 * unit);
    if (!out->semibold) out->semibold = out->body;
    if (!out->bold) out->bold = out->semibold;
    out->unit = unit;
    return out->body != nullptr;
}

void ui_theme_style(ImGuiStyle &s, float u) {
    s = ImGuiStyle();
    ImGui::StyleColorsDark(&s);
    s.WindowRounding = 10, s.ChildRounding = 8, s.FrameRounding = 5, s.PopupRounding = 8, s.GrabRounding = 7;
    s.TabRounding = 5, s.ScrollbarRounding = 4;
    s.WindowPadding = ImVec2(18, 18), s.FramePadding = ImVec2(11, 5), s.ItemSpacing = ImVec2(8, 6);
    s.ItemInnerSpacing = ImVec2(6, 4), s.CellPadding = ImVec2(8, 6);
    s.WindowBorderSize = 0, s.ChildBorderSize = 1, s.PopupBorderSize = 1, s.FrameBorderSize = 1;
    s.ScrollbarSize = 8, s.GrabMinSize = 14, s.IndentSpacing = 16, s.TabBarBorderSize = 1, s.SeparatorTextBorderSize = 1;
    ImVec4 *c = s.Colors;
    c[ImGuiCol_Text] = col(UI_TEXT);
    c[ImGuiCol_TextDisabled] = col(UI_MUTED);
    c[ImGuiCol_WindowBg] = col(UI_PANEL);
    c[ImGuiCol_ChildBg] = ImVec4(0, 0, 0, 0);
    c[ImGuiCol_PopupBg] = col(UI_POPUP);
    c[ImGuiCol_Border] = col(UI_BORDER);
    c[ImGuiCol_BorderShadow] = ImVec4(0, 0, 0, 0);
    c[ImGuiCol_FrameBg] = col(UI_CONTROL);
    c[ImGuiCol_FrameBgHovered] = col(UI_CONTROL_HOT);
    c[ImGuiCol_FrameBgActive] = col(UI_PRESSED);
    c[ImGuiCol_TitleBg] = c[ImGuiCol_TitleBgActive] = c[ImGuiCol_TitleBgCollapsed] = col(UI_BASE);
    c[ImGuiCol_MenuBarBg] = col(UI_BASE);
    c[ImGuiCol_ScrollbarBg] = ImVec4(0, 0, 0, 0);
    c[ImGuiCol_ScrollbarGrab] = col(UI_TRACK);
    c[ImGuiCol_ScrollbarGrabHovered] = col(UI_GRAB_HOT);
    c[ImGuiCol_ScrollbarGrabActive] = col(UI_GRAB_HELD);
    c[ImGuiCol_CheckMark] = col(UI_TEXT);
    c[ImGuiCol_SliderGrab] = col(UI_TEXT);
    c[ImGuiCol_SliderGrabActive] = ImVec4(1, 1, 1, 1);
    c[ImGuiCol_Button] = col(UI_CONTROL);
    c[ImGuiCol_ButtonHovered] = col(UI_CONTROL_HOT);
    c[ImGuiCol_ButtonActive] = col(UI_PRESSED);
    c[ImGuiCol_Header] = col(UI_HOVER);
    c[ImGuiCol_HeaderHovered] = col(UI_ROW_HOVER);
    c[ImGuiCol_HeaderActive] = col(UI_TRACK);
    c[ImGuiCol_Separator] = c[ImGuiCol_SeparatorHovered] = c[ImGuiCol_SeparatorActive] = col(UI_BORDER);
    c[ImGuiCol_ResizeGrip] = c[ImGuiCol_ResizeGripHovered] = c[ImGuiCol_ResizeGripActive] = ImVec4(0, 0, 0, 0);
    c[ImGuiCol_Tab] = col(UI_CONTROL);
    c[ImGuiCol_TabHovered] = col(UI_CONTROL_HOT);
    c[ImGuiCol_TabSelected] = col(UI_HOVER);
    c[ImGuiCol_TabSelectedOverline] = col(UI_ACCENT_LIGHT);
    c[ImGuiCol_TabDimmed] = col(UI_CONTROL);
    c[ImGuiCol_TabDimmedSelected] = col(UI_HOVER);
    c[ImGuiCol_PlotHistogram] = c[ImGuiCol_PlotLines] = col(UI_ACCENT);
    c[ImGuiCol_TableHeaderBg] = col(UI_RAISED);
    c[ImGuiCol_TableBorderStrong] = c[ImGuiCol_TableBorderLight] = col(UI_BORDER);
    c[ImGuiCol_TableRowBg] = ImVec4(0, 0, 0, 0);
    c[ImGuiCol_TableRowBgAlt] = ImVec4(1, 1, 1, 0.02f);
    c[ImGuiCol_TextLink] = col(UI_ACCENT_LIGHT);
    c[ImGuiCol_TextSelectedBg] = col(UI_ACCENT_DARK);
    c[ImGuiCol_DragDropTarget] = col(UI_ACCENT_LIGHT);
    c[ImGuiCol_NavCursor] = col(UI_ACCENT_LIGHT);
    c[ImGuiCol_NavWindowingHighlight] = col(UI_ACCENT_LIGHT);
    c[ImGuiCol_NavWindowingDimBg] = c[ImGuiCol_ModalWindowDimBg] = ImVec4(0, 0, 0, 0.55f);
    s.ScaleAllSizes(u);
}

float ui_unit(float w, float h, int text_pct) {
    float u = fminf(w / 1180.0f, h / 740.0f) * 1.25f;
    if (text_pct >= 50 && text_pct <= 200) u *= text_pct / 100.0f;
    return u < 0.6f ? 0.6f : u;
}

// ---- the wordmark pictures: one texture per picture and ImGui context (each context has its own renderer)
struct ImageSlot {
    ImGuiContext *ctx = nullptr;
    std::string file;
    UiImage img;
};
static ImageSlot g_images[8];

UiImage ui_image(const char *file) {
    ImGuiContext *ctx = ImGui::GetCurrentContext();
    for (ImageSlot &s : g_images)
        if (s.ctx == ctx && s.file == file) return s.img;
    ImageSlot *slot = nullptr;
    for (ImageSlot &s : g_images)
        if (!s.ctx && !slot) slot = &s;
    if (!slot) return UiImage();
    slot->ctx = ctx, slot->file = file;
    char path[1024], dev[256];
    snprintf(dev, sizeof dev, "docs/media/%s", file);  // (i18n-skip: a path)
    int w, h;
    if (rt_resource(file, dev, path, sizeof path) && exists(path)) {
        if (unsigned char *px = rt_image_rgba(path, &w, &h)) {
            slot->img.tex = (ImTextureID)ui_texture_rgba(px, w, h);
            if (slot->img.tex) slot->img.w = w, slot->img.h = h;
            rt_image_free(px);
        }
    }
    if (!slot->img.tex) fprintf(stderr, "[ui] no %s: drawn in text instead\n", file);
    return slot->img;
}

UiImage ui_wordmark(void) { return ui_image("wordmark.png"); }

void ui_wordmark_free(void) {
    ImGuiContext *ctx = ImGui::GetCurrentContext();
    for (ImageSlot &s : g_images) {
        if (s.ctx != ctx) continue;
        if (s.img.tex) ui_texture_free((unsigned long long)s.img.tex);
        s = ImageSlot();
    }
}

float ui_draw_subtitle(ImDrawList *dl, ImVec2 wordmark_at, float wordmark_h, const char *file, const char *text, ImU32 col) {
    UiImage wm = ui_wordmark(), sub = file && *file ? ui_image(file) : UiImage();
    // after a gap of 0.6 of the small capitals' height, level with their middle
    float x = wordmark_at.x + (wm.tex ? wordmark_h * wm.w / wm.h : 120 * wordmark_h / 20) +
              wordmark_h * UI_WORDMARK_SMALL_CAPS * 0.6f;
    float mid = wordmark_at.y + wordmark_h * UI_WORDMARK_MIDDLE;
    if (!wm.tex || !sub.tex) {  // (no pictures: the text in the body font)
        float fs = ImGui::GetFontSize() * 13 / 14;
        dl->AddText(ImGui::GetFont(), fs, ImVec2(x, mid - fs * 0.5f), col, text);
        return x + ImGui::GetFont()->CalcTextSizeA(fs, FLT_MAX, 0, text).x;
    }
    // the same lettering at 0.7 of the wordmark's size (the pictures are drawn at one scale); "Configuration"'s C hangs
    // below the line as the wordmark's R does, so its small capitals' middle is 0.33 from its picture's top
    float k = wordmark_h / wm.h, h = sub.h * k * 0.7f, w = h * sub.w / sub.h, y = mid - h * 0.333f;
    dl->AddImage(sub.tex, ImVec2(x, y), ImVec2(x + w, y + h), ImVec2(0, 0), ImVec2(1, 1), col);
    return x + w;
}

void ui_draw_wordmark(ImDrawList *dl, ImVec2 p, float h, bool shadow, const char *file) {
    UiImage wm = file ? ui_image(file) : UiImage();
    if (!wm.tex) wm = ui_wordmark();
    if (!wm.tex) {  // (no picture: the name in the bold font)
        ImFont *f = ImGui::GetFont();
        if (shadow) dl->AddText(f, h, ImVec2(p.x + h * 0.04f, p.y + h * 0.06f), IM_COL32(0, 10, 20, 150), "Rhoam");
        dl->AddText(f, h, p, UI_TEXT, "Rhoam");
        return;
    }
    float w = h * wm.w / wm.h;
    if (shadow) ui_draw_soft_shadow(dl, wm.tex, p, ImVec2(w, h), IM_COL32(0, 10, 20, 9));
    dl->AddImage(wm.tex, p, ImVec2(p.x + w, p.y + h));
}

void ui_draw_soft_shadow(ImDrawList *dl, ImTextureID tex, ImVec2 p, ImVec2 size, ImU32 col) {
    // the picture in col, very faint, down and right as the text's shadow above, there and on two small rings around
    // it: its edge fades out over ~5 % of the height (six stronger copies further apart showed as two shadows under
    // the sharp lettering; one sharp copy was harsh: user)
    float h = size.y;
    ImVec2 c(p.x + h * 0.04f, p.y + h * 0.06f);
    for (int ring = 0; ring < 3; ring++)
        for (int i = 0, n = ring ? 8 : 1; i < n; i++) {
            float a = (i + ring * 0.5f) / n * 6.2831853f, r = h * 0.012f * ring;
            ImVec2 o(c.x + cosf(a) * r, c.y + sinf(a) * r);
            dl->AddImage(tex, o, ImVec2(o.x + size.x, o.y + h), ImVec2(0, 0), ImVec2(1, 1), col);
        }
}

// ---- widgets
bool ui_button(const char *label, int kind, float u, const char *icon, ImVec2 size, bool enabled) {
    ImGuiStyle &st = ImGui::GetStyle();
    std::string text = icon ? std::string(icon) + "  " + label : std::string(label);
    ImVec2 ts = ImGui::CalcTextSize(text.c_str(), nullptr, true);
    float h = size.y > 0 ? size.y : 30 * u, w = size.x > 0 ? size.x : ts.x + 2 * (kind == UI_BTN_PRIMARY ? 16 : 12) * u;
    ImGui::PushID(label);
    ImGui::BeginDisabled(!enabled);
    ImVec2 p = ImGui::GetCursorScreenPos();
    bool pressed = ImGui::InvisibleButton("##btn", ImVec2(w, h), ImGuiButtonFlags_EnableNav);
    bool hov = ImGui::IsItemHovered(), held = ImGui::IsItemActive();
    ImU32 bg, border, fg;
    if (kind == UI_BTN_PRIMARY) bg = hov ? UI_ACCENT_HOT : UI_ACCENT, border = 0, fg = UI_ON_ACCENT;
    else if (kind == UI_BTN_DANGER)
        bg = hov ? IM_COL32(0x2A, 0x1A, 0x1D, 255) : 0, border = IM_COL32(0x5C, 0x2C, 0x33, 255), fg = UI_RED;
    else bg = held ? UI_PRESSED : hov ? UI_CONTROL_HOT : UI_CONTROL, border = UI_BORDER, fg = UI_TEXT;
    if (!enabled) fg = UI_MUTED, bg = kind == UI_BTN_PRIMARY ? UI_ACCENT_DIM : bg;
    ImDrawList *dl = ImGui::GetWindowDrawList();
    float r = st.FrameRounding;
    if (bg) dl->AddRectFilled(p, ImVec2(p.x + w, p.y + h), bg, r);
    if (border) dl->AddRect(p, ImVec2(p.x + w, p.y + h), border, r, 0, 1.0f);
    dl->AddText(ImVec2(p.x + (w - ts.x) * 0.5f, p.y + (h - ts.y) * 0.5f), fg, text.c_str());
    ImGui::EndDisabled();
    ImGui::PopID();
    return pressed && enabled;
}

void ui_pill(const char *text, int tone, float u) {
    static const ImU32 bg[] = {UI_CHIP, IM_COL32(0x1B, 0x2E, 0x1D, 255),
                               UI_ACCENT_TINT, IM_COL32(0x2B, 0x26, 0x10, 255),
                               IM_COL32(0x33, 0x1B, 0x1F, 255)};
    static const ImU32 fg[] = {UI_TEXT_DIM, UI_GREEN, UI_ACCENT_LIGHT, IM_COL32(0xF3, 0xDD, 0x6B, 255), UI_RED};
    if (tone < 0 || tone > 4) tone = 0;
    float fs = ImGui::GetFontSize() * 12 / 14;
    ImVec2 ts = ImGui::GetFont()->CalcTextSizeA(fs, FLT_MAX, 0, text);
    float px = 9 * u, py = 2 * u, h = ts.y + 2 * py;
    ImVec2 p = ImGui::GetCursorScreenPos();
    float line = ImGui::GetTextLineHeight();
    p.y += (line - h) * 0.5f;  // (centred on the line it sits on)
    ImGui::Dummy(ImVec2(ts.x + 2 * px, line));
    ImDrawList *dl = ImGui::GetWindowDrawList();
    dl->AddRectFilled(p, ImVec2(p.x + ts.x + 2 * px, p.y + h), bg[tone], h * 0.5f);
    dl->AddText(ImGui::GetFont(), fs, ImVec2(p.x + px, p.y + py), fg[tone], text);
}

void ui_card_begin(const char *id, float u, float width) {
    ImGui::PushStyleColor(ImGuiCol_ChildBg, col(UI_RAISED));
    ImGui::PushStyleColor(ImGuiCol_Border, col(UI_BORDER));
    ImGui::PushStyleVar(ImGuiStyleVar_ChildRounding, 8 * u);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(16 * u, 14 * u));
    ImGui::BeginChild(id, ImVec2(width, 0),
                      ImGuiChildFlags_Borders | ImGuiChildFlags_AutoResizeY | ImGuiChildFlags_AlwaysUseWindowPadding,
                      ImGuiWindowFlags_NavFlattened | ImGuiWindowFlags_NoScrollbar);
    ImGui::PopStyleVar(2);
    ImGui::PopStyleColor(2);
}

void ui_card_end(void) { ImGui::EndChild(); }

void ui_page_title(const char *title, const char *subtitle, float u, const UiFonts &f) {
    if (f.bold) ImGui::PushFont(f.bold);
    ImGui::TextUnformatted(title);
    if (f.bold) ImGui::PopFont();
    if (subtitle && *subtitle) {
        ImGui::PushStyleColor(ImGuiCol_Text, col(UI_MUTED));
        ImGui::SetWindowFontScale(13.0f / 14);
        ImGui::PushTextWrapPos(0);
        ImGui::TextUnformatted(subtitle);
        ImGui::PopTextWrapPos();
        ImGui::SetWindowFontScale(1);
        ImGui::PopStyleColor();
    }
    ImGui::Dummy(ImVec2(0, 6 * u));
}

void ui_icon_text(const char *icon, ImU32 icon_col, const char *text, ImU32 text_col) {
    if (icon) {
        ImGui::PushStyleColor(ImGuiCol_Text, col(icon_col));
        ImGui::TextUnformatted(icon);
        ImGui::PopStyleColor();
        ImGui::SameLine();
    }
    ImGui::PushStyleColor(ImGuiCol_Text, col(text_col));
    ImGui::TextUnformatted(text);
    ImGui::PopStyleColor();
}

// ---- the pages' navigation, in the layout the player chose (Video > Menu layout)
// What a layout's navigation measures, fitted into the room it has: every size times k, so a long language's names, a
// big menu text size and the in-game menu's extra pages still fit (at 0.6 it scrolls instead of shrinking further)
struct NavFit {
    float k = 1;       // the fit: sizes are in units of k * u
    float thick = 0;   // the rail's width; the strip's or the dock's height
    float item_w = 0;  // one width for the rail's and the dock's items
    float total = 0;   // what the items take along the navigation
    bool settings = false, bottom = false;  // (there are pages under SETTINGS; at the far end)
};

static float nav_text_w(float fs, const char *text) { return ImGui::GetFont()->CalcTextSizeA(fs, FLT_MAX, 0, text).x; }
static float nav_clamp(float v, float lo, float hi) { return v < lo ? lo : v > hi ? hi : v; }

// A tab of the strip: an icon, then the name
static float nav_tab_w(const UiNavPage &p, float ku) {
    return 18 * ku + (p.icon ? 13 * ku * 1.15f + 5 * ku : 0) + nav_text_w(13 * ku, tr(p.name));
}

static NavFit nav_fit(int layout, const UiNavPage *pages, int n, float u, float along) {
    NavFit f;
    for (int i = 0; i < n; i++) f.settings |= pages[i].group == 1, f.bottom |= pages[i].group == 2;
    std::string heading = tr_upper(tr("Settings"));
    if (layout == UI_NAV_SIDE) {  // icons with their names under them, one above the other
        float need = (12 + n * 42 + (n - 1) * 2 + (f.settings ? 22 : 0) + (f.bottom ? 6 : 0)) * u;
        f.k = nav_clamp(along / need, 0.6f, 1);
        float ku = f.k * u, widest = 0;
        for (int i = 0; i < n; i++) widest = fmaxf(widest, nav_text_w(10 * ku, tr(pages[i].name)));
        f.item_w = floorf(nav_clamp(widest + 12 * ku, 58 * ku, 88 * ku));
        f.thick = f.item_w + floorf(6 * ku) * 2;
        f.total = need * f.k;
    } else if (layout == UI_NAV_TOP) {  // tabs: an icon and the name, side by side
        auto need = [&](float ku) {
            float w = 20 * ku + (n - 1) * 2 * ku;
            for (int i = 0; i < n; i++) w += nav_tab_w(pages[i], ku);
            if (f.settings) w += 18 * ku + nav_text_w(9 * ku, heading.c_str());
            if (f.bottom) w += 14 * ku;
            return w;
        };
        f.k = nav_clamp(along / need(u), 0.6f, 1);
        f.total = need(f.k * u);
        f.thick = floorf(38 * u * fmaxf(f.k, 0.8f));
    } else {  // the dock: icons with their names under them, side by side
        float widest = 0;
        for (int i = 0; i < n; i++) widest = fmaxf(widest, nav_text_w(10.5f * u, tr(pages[i].name)));
        float w = nav_clamp(widest + 14 * u, 62 * u, 86 * u);
        float need = 16 * u + n * w + (n - 1) * 3 * u + (f.settings ? 20 * u : 0) + (f.bottom ? 15 * u : 0);
        f.k = nav_clamp(along / need, 0.6f, 1);
        f.item_w = floorf(w * f.k);
        f.total = need * f.k;
        f.thick = floorf(64 * u * fmaxf(f.k, 0.75f));
    }
    return f;
}

float ui_nav_size(int layout, const UiNavPage *pages, int n, float u, float along) {
    return nav_fit(layout, pages, n, u, along).thick;
}

// Text centred on cx, at most w wide (drawn smaller when it is wider: nothing is cut off)
static void nav_text_fit(ImDrawList *dl, float fs, float cx, float y, float w, ImU32 c, const char *text) {
    float tw = nav_text_w(fs, text);
    if (tw > w && tw > 0) y += (fs - fs * w / tw) * 0.5f, fs *= w / tw, tw = w;
    dl->AddText(ImGui::GetFont(), fs, ImVec2(floorf(cx - tw * 0.5f), floorf(y)), c, text);
}

// Text read upwards, its middle at c, at most len long
static void nav_text_up(ImDrawList *dl, float fs, ImVec2 c, float len, ImU32 col, const char *text) {
    float tw = nav_text_w(fs, text);
    if (tw > len && tw > 0) fs *= len / tw, tw = len;
    int first = dl->VtxBuffer.Size;
    dl->AddText(ImGui::GetFont(), fs, ImVec2(floorf(c.x - tw * 0.5f), floorf(c.y - fs * 0.5f)), col, text);
    for (int i = first; i < dl->VtxBuffer.Size; i++) {  // (drawn level, then a quarter turn about c)
        ImVec2 d(dl->VtxBuffer[i].pos.x - c.x, dl->VtxBuffer[i].pos.y - c.y);
        dl->VtxBuffer[i].pos = ImVec2(c.x + d.y, c.y - d.x);
    }
}

int ui_nav(int layout, const UiNavPage *pages, int n, int cur, float u, ImVec2 size, bool *focused, int focus_page,
           bool *activated, float round_bottom) {
    if (activated) *activated = false;
    if (layout != UI_NAV_TOP && layout != UI_NAV_BOTTOM) layout = UI_NAV_SIDE;
    bool rail = layout == UI_NAV_SIDE, tabs = layout == UI_NAV_TOP;
    float along = rail ? size.y : size.x;
    NavFit fit = nav_fit(layout, pages, n, u, along);
    float ku = fit.k * u, line = fmaxf(1, floorf(u));
    bool scrolls = fit.total > along + 1;
    std::string heading = tr_upper(tr("Settings"));
    {   // behind it: the base colour (the dock at the foot of a rounded window: its corners), a line towards the page
        ImDrawList *back = ImGui::GetWindowDrawList();
        ImVec2 a = ImGui::GetCursorScreenPos(), b(a.x + size.x, a.y + size.y);
        back->AddRectFilled(a, b, UI_BASE, round_bottom, round_bottom > 0 ? ImDrawFlags_RoundCornersBottom : 0);
        if (!rail) back->AddRectFilled(a, ImVec2(b.x, a.y + line), UI_BORDER);
    }
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
    ImGui::PushStyleVar(ImGuiStyleVar_ChildRounding, 0);
    ImGui::PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(0, 0));
    ImGui::BeginChild("##sidebar", size, ImGuiChildFlags_None,
                      ImGuiWindowFlags_NoScrollbar | (scrolls ? 0 : ImGuiWindowFlags_NoScrollWithMouse));
    ImGui::PopStyleVar(3);
    ImGuiWindow *win = ImGui::GetCurrentWindow();
    ImDrawList *dl = ImGui::GetWindowDrawList();
    ImVec2 wp = ImGui::GetWindowPos();
    if (scrolls && !rail && ImGui::IsWindowHovered() && ImGui::GetIO().MouseWheel != 0)  // (the wheel moves a row too)
        ImGui::SetScrollX(ImGui::GetScrollX() - ImGui::GetIO().MouseWheel * 60 * u);
    int *shown = ImGui::GetStateStorage()->GetIntRef(ImGui::GetID("##shown"), -999);  // (the page of the frame before)
    int pick = cur;
    bool any_focus = false;
    // one page's item in the rectangle at p (the window's own coordinates, before scrolling)
    auto item = [&](const UiNavPage &pg, ImVec2 p, ImVec2 sz) {
        const char *label = tr(pg.name);
        bool selected = pg.id == cur;
        ImGui::PushID(pg.name);
        ImGui::BeginDisabled(!pg.on);
        ImGui::SetCursorPos(p);
        ImVec2 a = ImGui::GetCursorScreenPos(), b(a.x + sz.x, a.y + sz.y);
        ImGui::PushStyleColor(ImGuiCol_NavCursor, ImVec4(0, 0, 0, 0));  // (the item's own highlight shows the selection)
        bool pressed = ImGui::InvisibleButton("##nav", sz, ImGuiButtonFlags_EnableNav) && pg.on;
        ImGui::PopStyleColor();
        bool hov = ImGui::IsItemHovered(), foc = ImGui::IsItemFocused() && GImGui->NavCursorVisible;
        ImU32 fg = !pg.on ? UI_FAINT : selected || hov || foc ? UI_TEXT : UI_TEXT_DIM;
        ImU32 icon_col = selected && pg.on ? UI_ACCENT_LIGHT : fg;
        float r = (tabs ? 5 : rail ? 6 : 8) * ku, cx = (a.x + b.x) * 0.5f;
        ImVec2 fa = a, fb = b;  // (a tab's highlight leaves the strip's edges free)
        if (tabs) fa.y += floorf(5 * ku), fb.y -= floorf(5 * ku);
        if (selected && !tabs) dl->AddRectFilled(fa, fb, UI_HOVER, r);
        else if (hov || foc) dl->AddRectFilled(fa, fb, UI_NAV_HOVER, r);
        if (foc) dl->AddRect(fa, fb, UI_ACCENT_LIGHT, r, 0, fmaxf(1.0f, 1.5f * u));
        ImFont *font = ImGui::GetFont();
        if (tabs) {
            float fs = 13 * ku, x = a.x + 9 * ku, y = floorf(a.y + (sz.y - fs) * 0.5f);
            if (pg.icon) dl->AddText(font, fs, ImVec2(floorf(x), y), icon_col, pg.icon), x += fs * 1.15f + 5 * ku;
            dl->AddText(font, fs, ImVec2(floorf(x), y), fg, label);
            if (selected)  // the accent under the selected tab
                dl->AddRectFilled(ImVec2(a.x + 5 * ku, b.y - fmaxf(2, floorf(3 * ku))), ImVec2(b.x - 5 * ku, b.y), UI_ACCENT_LIGHT,
                                  2 * ku, ImDrawFlags_RoundCornersTop);
        } else {
            float is = (rail ? 15 : 17) * ku, ls = (rail ? 10 : 10.5f) * ku, gap = (rail ? 3 : 4) * ku;
            float y = a.y + (sz.y - is - gap - ls) * 0.5f;
            if (pg.icon) nav_text_fit(dl, is, cx, y, sz.x, icon_col, pg.icon);
            nav_text_fit(dl, ls, cx, y + is + gap, sz.x - 6 * ku, fg, label);
            if (selected && rail)  // the accent at the window's edge, beside the selected page
                dl->AddRectFilled(ImVec2(wp.x, a.y + 9 * ku), ImVec2(wp.x + fmaxf(2, floorf(3 * ku)), b.y - 9 * ku), UI_ACCENT_LIGHT,
                                  2 * ku, ImDrawFlags_RoundCornersRight);
            else if (selected)  // (the dock: under it, on the window's edge)
                dl->AddRectFilled(ImVec2(cx - 11 * ku, wp.y + size.y - fmaxf(2, floorf(3 * ku))), ImVec2(cx + 11 * ku, wp.y + size.y),
                                  UI_ACCENT_LIGHT, 2 * ku, ImDrawFlags_RoundCornersTop);
        }
        if (pressed) {
            pick = pg.id;
            if (activated) *activated = true;
        }
        if (focus_page == pg.id) {
            ImGui::SetFocusID(ImGui::GetItemID(), win);
            ImGui::SetNavCursorVisible(true);
        }
        if (foc) {
            any_focus = true;
            if (pg.on && pg.id != cur && pick == cur) pick = pg.id;  // (the page follows the controller's cursor)
        }
        if (scrolls && selected && (*shown != cur || focus_page == pg.id)) ImGui::ScrollToItem();  // (a new page: in view)
        ImGui::EndDisabled();
        ImGui::PopID();
    };
    int last = 0;  // (the pages at the far end: how many)
    for (int i = 0; i < n; i++) last += pages[i].group == 2;
    bool headed = false;
    if (rail) {
        float px = floorf(6 * ku), y = floorf(6 * ku), h = floorf(42 * ku), gap = floorf(2 * ku);
        for (int i = 0; i < n; i++) {
            if (pages[i].group == 2) continue;
            if (pages[i].group == 1 && !headed) {  // SETTINGS, under a line
                ImVec2 o(wp.x + px - ImGui::GetScrollX(), wp.y + y - ImGui::GetScrollY());
                dl->AddRectFilled(ImVec2(o.x, o.y + floorf(5 * ku)), ImVec2(o.x + fit.item_w, o.y + floorf(5 * ku) + line), UI_BORDER);
                nav_text_fit(dl, 8 * ku, o.x + fit.item_w * 0.5f, o.y + 10 * ku, fit.item_w, UI_MUTED, heading.c_str());
                y += floorf(22 * ku), headed = true;
            }
            item(pages[i], ImVec2(px, y), ImVec2(fit.item_w, h));
            y += h + gap;
        }
        if (last) {  // (at the foot of the rail)
            y = fmaxf(y + floorf(4 * ku), scrolls ? 0 : size.y - floorf(6 * ku) - last * (h + gap) + gap);
            for (int i = 0; i < n; i++)
                if (pages[i].group == 2) item(pages[i], ImVec2(px, y), ImVec2(fit.item_w, h)), y += h + gap;
        }
        ImGui::SetCursorPos(ImVec2(0, y - gap));
        ImGui::Dummy(ImVec2(1, scrolls ? floorf(6 * ku) : 0));
    } else if (tabs) {
        float x = floorf(10 * ku), gap = floorf(2 * ku), fs = 9 * ku;
        for (int i = 0; i < n; i++) {
            if (pages[i].group == 2) continue;
            if (pages[i].group == 1 && !headed) {  // a line, then SETTINGS
                ImVec2 o(wp.x + x - ImGui::GetScrollX(), wp.y);
                dl->AddRectFilled(ImVec2(o.x + floorf(6 * ku), o.y + size.y * 0.5f - 8 * ku),
                                  ImVec2(o.x + floorf(6 * ku) + line, o.y + size.y * 0.5f + 8 * ku), UI_BORDER);
                dl->AddText(ImGui::GetFont(), fs, ImVec2(floorf(o.x + 14 * ku), floorf(o.y + (size.y - fs) * 0.5f)), UI_MUTED,
                            heading.c_str());
                x += floorf(18 * ku + nav_text_w(fs, heading.c_str())), headed = true;
            }
            float w = floorf(nav_tab_w(pages[i], ku));
            item(pages[i], ImVec2(x, 0), ImVec2(w, size.y));
            x += w + gap;
        }
        if (last) {  // (at the right end of the strip)
            float w = 0;
            for (int i = 0; i < n; i++)
                if (pages[i].group == 2) w += floorf(nav_tab_w(pages[i], ku)) + gap;
            x = fmaxf(x + floorf(12 * ku), scrolls ? 0 : size.x - floorf(10 * ku) - w + gap);
            for (int i = 0; i < n; i++)
                if (pages[i].group == 2) {
                    float tw = floorf(nav_tab_w(pages[i], ku));
                    item(pages[i], ImVec2(x, 0), ImVec2(tw, size.y));
                    x += tw + gap;
                }
        }
        ImGui::SetCursorPos(ImVec2(x - gap, 0));
        ImGui::Dummy(ImVec2(scrolls ? floorf(10 * ku) : 0, 1));
    } else {
        float gap = floorf(3 * ku), h = size.y - 2 * floorf(6 * ku * fmaxf(1, 0.75f / fit.k)), y = floorf((size.y - h) * 0.5f);
        float x = scrolls ? floorf(8 * ku) : floorf((size.x - fit.total) * 0.5f + 8 * ku);
        auto rule = [&](float at) {  // a short line between two groups
            ImVec2 o(wp.x + at - ImGui::GetScrollX(), wp.y + size.y * 0.5f);
            dl->AddRectFilled(ImVec2(o.x, o.y - 15 * ku), ImVec2(o.x + line, o.y + 15 * ku), UI_BORDER);
        };
        for (int i = 0; i < n; i++) {
            if (pages[i].group == 2) continue;
            if (pages[i].group == 1 && !headed) {  // a line, then SETTINGS read upwards
                rule(x + floorf(3 * ku));
                nav_text_up(dl, 8 * ku, ImVec2(floorf(wp.x + x + 12 * ku - ImGui::GetScrollX()), floorf(wp.y + size.y * 0.5f)),
                            h - 4 * ku, UI_MUTED, heading.c_str());
                x += floorf(20 * ku), headed = true;
            }
            item(pages[i], ImVec2(x, y), ImVec2(fit.item_w, h));
            x += fit.item_w + gap;
        }
        if (last) {
            rule(x + floorf(5 * ku));
            x += floorf(15 * ku) - gap;
            for (int i = 0; i < n; i++)
                if (pages[i].group == 2) item(pages[i], ImVec2(x, y), ImVec2(fit.item_w, h)), x += fit.item_w + gap;
        }
        ImGui::SetCursorPos(ImVec2(x - gap, 0));
        ImGui::Dummy(ImVec2(scrolls ? floorf(8 * ku) : 0, 1));
    }
    *shown = cur;
    ImGui::EndChild();
    if (focused) *focused = any_focus;
    return pick;
}

int ui_nav_step(const UiNavPage *pages, int n, int cur, int dir) {
    int at = 0;
    for (int i = 0; i < n; i++)
        if (pages[i].id == cur) at = i;
    for (int k = 1; k <= n; k++) {
        int i = ((at + dir * k) % n + n) % n;
        if (pages[i].on) return pages[i].id;
    }
    return cur;
}

void ui_progress(float f, float w, float u) {
    f = f < 0 ? 0 : f > 1 ? 1 : f;
    ImVec2 p = ImGui::GetCursorScreenPos();
    float h = 6 * u, line = ImGui::GetTextLineHeight();
    p.y += (line - h) * 0.5f;
    ImGui::Dummy(ImVec2(w, line));
    ImDrawList *dl = ImGui::GetWindowDrawList();
    dl->AddRectFilled(p, ImVec2(p.x + w, p.y + h), UI_TRACK, h * 0.5f);
    if (f > 0) dl->AddRectFilled(p, ImVec2(p.x + w * f, p.y + h), UI_ACCENT, h * 0.5f);
}
