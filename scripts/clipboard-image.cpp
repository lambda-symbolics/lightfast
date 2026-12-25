#include <FL/Fl.H>
#include <FL/Fl_Copy_Surface.H>
#include <FL/Fl_PNG_Image.H>
#include <FL/fl_draw.H>

extern "C" {

// Offer a small native image without desktop clipboard helper programs.
void clfl_test_copy_image()
{
    Fl_Copy_Surface surface(12, 8);
    Fl_Surface_Device::push_current(&surface);
    fl_color(FL_RED);
    fl_rectf(0, 0, 12, 8);
    Fl_Surface_Device::pop_current();
}

int clfl_test_png_valid(const char *path)
{
    Fl_PNG_Image image(path);
    if (image.fail() || image.data_w() != 12 || image.data_h() != 8 || image.d() < 3) {
        return 0;
    }
    const auto *pixels = reinterpret_cast<const unsigned char *>(image.data()[0]);
    return pixels && pixels[0] == 255 && pixels[1] == 0 && pixels[2] == 0;
}

} // extern "C"
