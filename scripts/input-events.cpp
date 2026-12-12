#include "../native/cl_fltk_bridge.hpp"

// Give FLTK's widget handlers controlled event fields without a window manager
// or an operating-system event injector. Exercise the actual bridge callbacks.
extern "C" int lightfast_smoke_key(clfl_bridge::widget_id id)
{
    static char text[] = "\xc3\xa9\0x";
    auto *widget = clfl_bridge::find_widget(id);
    Fl::e_state = FL_SHIFT | FL_COMMAND;
    Fl::e_keysym = 'e';
    Fl::e_text = text;
    Fl::e_length = sizeof(text) - 1;
    return widget->handle(FL_KEYDOWN);
}

extern "C" int lightfast_smoke_wheel(clfl_bridge::widget_id id)
{
    auto *widget = clfl_bridge::find_widget(id);
    Fl::e_x = widget->x() + 17;
    Fl::e_y = widget->y() + 29;
    Fl::e_dx = -2;
    Fl::e_dy = 3;
    Fl::e_keysym = FL_Button;
    Fl::e_state = FL_ALT;
    return widget->handle(FL_MOUSEWHEEL);
}

extern "C" int lightfast_smoke_styles(clfl_bridge::widget_id id, const char *expected)
{
    auto *display = dynamic_cast<Fl_Text_Display *>(clfl_bridge::find_widget(id));
    if (!display || !display->style_buffer()) {
        return 0;
    }
    char *bytes = display->style_buffer()->text();
    const bool match = bytes && std::strcmp(bytes, expected) == 0;
    std::free(bytes);
    return match;
}

extern "C" int lightfast_smoke_copy_key(clfl_bridge::widget_id id, int insert)
{
    static char text[] = "";
    auto *widget = clfl_bridge::find_widget(id);
    Fl::e_state = FL_COMMAND;
    Fl::e_keysym = insert ? FL_Insert : 'c';
    Fl::e_text = text;
    Fl::e_length = 0;
    return widget->handle(FL_KEYDOWN);
}
