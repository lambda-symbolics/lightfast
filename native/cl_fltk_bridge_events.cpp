#include "cl_fltk_bridge.hpp"

namespace clfl_bridge {

void dispatch_callback(Fl_Widget *widget, void *)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        return;
    }

    Entry *entry = find_entry(found->second);
    if (!entry) {
        return;
    }

    auto callback = entry->callbacks.find(entry->default_event);
    if (callback == entry->callbacks.end()) {
        callback = entry->callbacks.find(EVENT_ACTIVATE);
    }
    if (callback == entry->callbacks.end()) {
        callback = entry->callbacks.find(EVENT_CHANGE);
    }
    if (callback == entry->callbacks.end() || !callback->second.callback ||
        (callback->first != EVENT_ACTIVATE && callback->first != EVENT_CHANGE)) {
        return;
    }
    const std::string value = widget_callback_value_string(widget);
    callback->second.callback(found->second,
                              callback->first,
                              value.c_str(),
                              callback->second.token);
}

void menu_dispatch_callback(Fl_Widget *, void *data)
{
    auto *menu_callback = static_cast<MenuCallback *>(data);
    if (!menu_callback || !menu_callback->callback) {
        return;
    }
    menu_callback->callback(menu_callback->widget,
                            EVENT_MENU,
                            menu_callback->path.c_str(),
                            menu_callback->token);
}

void timer_dispatch_callback(void *data)
{
    auto *timer = static_cast<TimerEntry *>(data);
    if (!timer) {
        return;
    }

    const widget_id id = timer->id;
    if (timer->callback) {
        timer->callback(0, EVENT_TIMER, "", timer->token);
    }

    const auto found = g_timers.find(id);
    if (found == g_timers.end()) {
        return;
    }

    if (found->second->repeat) {
        Fl::repeat_timeout(found->second->interval, timer_dispatch_callback, found->second.get());
    } else {
        g_timers.erase(found);
    }
}

void dispatch_resize_callback(Fl_Widget *widget)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        return;
    }

    Entry *entry = find_entry(found->second);
    if (entry) {
        auto callback = entry->callbacks.find(EVENT_RESIZE);
        if (callback != entry->callbacks.end() && callback->second.callback) {
            char value[64];
            std::snprintf(value, sizeof(value), "%d %d", widget->w(), widget->h());
            callback->second.callback(found->second,
                                      EVENT_RESIZE,
                                      value,
                                      callback->second.token);
        }
    }
}

void dispatch_draw_callback(Fl_Widget *widget)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        return;
    }

    Entry *entry = find_entry(found->second);
    if (!entry) {
        return;
    }

    auto callback = entry->callbacks.find(EVENT_DRAW);
    if (callback != entry->callbacks.end() && callback->second.callback) {
        callback->second.callback(found->second,
                                  EVENT_DRAW,
                                  "",
                                  callback->second.token);
    }
}

static std::string mouse_event_value(Fl_Widget *widget)
{
    char value[128];
    std::snprintf(value,
                  sizeof(value),
                  "%d %d %d %d %d %d",
                  Fl::event_x() - widget->x(),
                  Fl::event_y() - widget->y(),
                  Fl::event_button(),
                  Fl::event_dx(),
                  Fl::event_dy(),
                  Fl::event_state());
    return value;
}

static std::string key_event_value()
{
    char value[160];
    const char *text = Fl::event_text();
    std::snprintf(value,
                  sizeof(value),
                  "%d %d %s",
                  Fl::event_key(),
                  Fl::event_state(),
                  text ? text : "");
    return value;
}

bool typed_input_event(int event)
{
    switch (event) {
    case EVENT_KEY:
    case EVENT_PUSH:
    case EVENT_DRAG:
    case EVENT_RELEASE:
    case EVENT_WHEEL:
    case EVENT_ENTER:
    case EVENT_MOVE:
    case EVENT_LEAVE:
        return true;
    default:
        return false;
    }
}

bool dispatch_input_callback(Fl_Widget *widget, int event, const char *value)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        return false;
    }

    Entry *entry = find_entry(found->second);
    if (!entry) {
        return false;
    }

    auto callback = entry->callbacks.find(event);
    if (callback == entry->callbacks.end() || !callback->second.callback) {
        return false;
    }

    const auto slot = callback->second;
    std::string legacy_value;
    if (!value && !slot.typed_input) {
        legacy_value = event == EVENT_KEY ? key_event_value() : mouse_event_value(widget);
        value = legacy_value.c_str();
    }
    slot.callback(found->second, event, value ? value : "", slot.token);
    return true;
}

bool has_callback(Fl_Widget *widget, int event)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        return false;
    }
    Entry *entry = find_entry(found->second);
    if (!entry) {
        return false;
    }
    const auto callback = entry->callbacks.find(event);
    return callback != entry->callbacks.end() && callback->second.callback;
}

namespace {

struct Placeholder {
    std::string text;
    int font = 0;
};

std::unordered_map<Fl_Widget *, Placeholder> g_placeholders;

} // namespace

void set_placeholder(Fl_Widget *widget, const char *text, int font)
{
    if (!widget) {
        return;
    }
    if (!text || !*text) {
        g_placeholders.erase(widget);
    } else {
        g_placeholders[widget] = Placeholder{text, font};
    }
    widget->redraw();
}

void forget_placeholder(Fl_Widget *widget)
{
    g_placeholders.erase(widget);
}

void draw_placeholder(Fl_Widget *widget, bool empty, int x, int y, int height, int size)
{
    if (!empty) {
        return;
    }
    const auto found = g_placeholders.find(widget);
    if (found == g_placeholders.end()) {
        return;
    }
    fl_font(static_cast<Fl_Font>(found->second.font), size);
    fl_color(FL_FOREGROUND_COLOR);
    const int line = fl_height();
    const int top = height > 0 ? y + (height - line) / 2 : y;
    fl_draw(found->second.text.c_str(), x, top + line - fl_descent());
}

bool dispatch_consumable_input(Fl_Widget *widget, int event)
{
    g_event_consumed = false;
    dispatch_input_callback(widget, event);
    const bool consumed = g_event_consumed;
    g_event_consumed = false;
    return consumed;
}

void window_event_callback(Fl_Widget *widget, void *)
{
    const auto found = g_widget_ids.find(widget);
    if (found == g_widget_ids.end()) {
        finish_window_close(widget);
        return;
    }

    Entry *entry = find_entry(found->second);
    if (entry) {
        auto callback = entry->callbacks.find(EVENT_CLOSE);
        if (callback != entry->callbacks.end() && callback->second.callback) {
            const std::string value = widget_value_string(widget);
            g_window_close_cancelled = false;
            ++g_window_close_callback_depth;
            callback->second.callback(found->second,
                                      EVENT_CLOSE,
                                      value.c_str(),
                                      callback->second.token);
            --g_window_close_callback_depth;
            // The callback may have asked for the window to stay — an
            // application with unsaved work puts its question there.
            if (g_window_close_cancelled) {
                g_window_close_cancelled = false;
                return;
            }
            finish_window_close(widget);
            return;
        }
    }
    finish_window_close(widget);
}

bool any_visible_windows()
{
    for (Fl_Window *window = Fl::first_window(); window; window = Fl::next_window(window)) {
        if (window->shown() && window->visible()) {
            return true;
        }
    }
    return false;
}

void finish_window_close(Fl_Widget *widget)
{
    if (widget && widget->visible()) {
        widget->hide();
    }
    if (g_quit_requested || !any_visible_windows()) {
        clear_timers();
        Fl::program_should_quit(1);
        break_event_wait();
    }
}

void clear_timers()
{
    for (auto &timer : g_timers) {
        Fl::remove_timeout(timer_dispatch_callback, timer.second.get());
    }
    g_timers.clear();
}

void request_quit()
{
    g_quit_requested = true;
    clear_timers();
    if (g_window_close_callback_depth == 0) {
        Fl::hide_all_windows();
    }
    Fl::program_should_quit(1);
    break_event_wait();
}

} // namespace clfl_bridge
