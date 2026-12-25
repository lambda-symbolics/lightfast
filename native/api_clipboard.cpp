#include "cl_fltk_bridge.hpp"

#include <FL/Fl_PNG_Image.H>

using namespace clfl_bridge;

namespace {

// Wayland inspects the receiver's top window while decoding an external image.
// A detached hidden window supplies that context without depending on the lifetime
// of an application window. It is never shown and owns no native surface.
class ImagePasteReceiver : public Fl_Window {
    std::string path_;
    clfl_callback callback_;
    widget_id token_;

    void finish(bool success)
    {
        Fl::remove_timeout(expire, this);
        const auto callback = callback_;
        const auto token = token_;
        const std::string path = std::move(path_);
        callback_ = nullptr;
        if (callback) {
            callback(0, EVENT_CHANGE, success ? path.c_str() : "", token);
        }
    }

    static void expire(void *data)
    {
        auto *receiver = static_cast<ImagePasteReceiver *>(data);
        receiver->finish(false);
        // FLTK may still deliver to this address. Keep the inert receiver until
        // that event arrives, rather than freeing a pending clipboard target.
    }

public:
    ImagePasteReceiver(const char *path, clfl_callback callback, widget_id token)
        : Fl_Window(1, 1), path_(path), callback_(callback), token_(token)
    {
        end();
        Fl::add_timeout(30.0, expire, this);
    }

    void draw() override {}

    int handle(int event) override
    {
        if (event != FL_PASTE) {
            return 0;
        }
        bool success = false;
        if (Fl::event_clipboard_type() && std::strcmp(Fl::event_clipboard_type(), Fl::clipboard_image) == 0) {
            std::unique_ptr<Fl_RGB_Image> image(static_cast<Fl_RGB_Image *>(Fl::event_clipboard()));
            if (callback_ && image && image->data() && image->data_w() > 0 && image->data_h() > 0) {
                success = fl_write_png(path_.c_str(), image.get()) == 0;
            }
        }
        finish(success);
        Fl::delete_widget(this);
        return 1;
    }
};

} // namespace

extern "C" {

/// Request an image from the system clipboard and report its PNG path or an
/// empty string through CALLBACK. Call on the FLTK interface thread.
int clfl_paste_image(const char *path, clfl_callback callback, widget_id token)
{
    if (!path || !*path || !callback || !Fl::clipboard_contains(Fl::clipboard_image)) {
        return 0;
    }
    auto *parent = Fl_Group::current();
    Fl_Group::current(nullptr);
    auto *receiver = new ImagePasteReceiver(path, callback, token);
    Fl_Group::current(parent);
    Fl::paste(*receiver, 1, Fl::clipboard_image);
    return 1;
}

} // extern "C"
