FLTK_CONFIG ?= fltk-config
CXX ?= c++
# The Lisp that runs the checks and the galleries. A gallery run unattended
# wants SBCL="sbcl --non-interactive", so that an error ends it.
SBCL ?= sbcl
RUN_DISPLAY ?= :0

# The host decides the library's name, how it is linked and which font system
# the bridge talks to: fontconfig and Pango on Linux, CoreText on macOS.
HOST := $(shell uname -s)
ifeq ($(HOST),Darwin)
BRIDGE := build/liblightfast.dylib
HOST_CXXFLAGS :=
HOST_LDFLAGS := -dynamiclib
HOST_LIBS := -framework CoreText -framework CoreFoundation
# Homebrew's fltk-config names the directory of the libpng FLTK was built
# against, which the next libpng upgrade removes. Homebrew's own lib directory
# always holds the image libraries.
HOMEBREW_PREFIX := $(shell brew --prefix 2>/dev/null)
ifneq ($(HOMEBREW_PREFIX),)
HOST_LDFLAGS += -L$(HOMEBREW_PREFIX)/lib
endif
# Cocoa needs no display variable.
GUI_ENV :=
else
BRIDGE := build/liblightfast.so
HOST_CXXFLAGS := $(shell pkg-config --cflags pangoft2 fontconfig gio-2.0)
HOST_LDFLAGS := -shared
HOST_LIBS := $(shell pkg-config --libs pangoft2 fontconfig gio-2.0)
GUI_ENV := DISPLAY=$(RUN_DISPLAY)
endif

SOURCES := native/api_core.cpp \
           native/api_geometry.cpp \
           native/api_metrics.cpp \
           native/api_drawing.cpp \
           native/api_images.cpp \
           native/api_capture.cpp \
           native/api_clipboard.cpp \
           native/api_controls.cpp \
           native/api_dialogs.cpp \
           native/api_floats.cpp \
           native/api_fonts.cpp \
           native/api_runtime.cpp \
           native/api_text.cpp \
           native/api_widgets.cpp \
           native/cl_fltk_bridge_state.cpp \
           native/cl_fltk_bridge_events.cpp \
           native/cl_fltk_bridge_style.cpp \
           native/cl_fltk_bridge_tables.cpp \
           native/cl_fltk_bridge_text.cpp \
           native/cl_fltk_bridge_stock_icons.cpp \
           native/cl_fltk_bridge_values.cpp \
           native/cl_fltk_bridge_widgets.cpp
STOCK_ICONS := $(wildcard native/*.xpm)
CXXFLAGS += -std=c++17 -fPIC -O2 -Wall -Wextra $(shell $(FLTK_CONFIG) --use-images --cxxflags) $(HOST_CXXFLAGS)
FLTK_LDFLAGS := $(shell $(FLTK_CONFIG) --use-images --ldflags)
# pkgsrc's fltk-config names libpng twice, as png16 and as png, and installs
# only the first, so the second is dropped where the first is named.
ifneq ($(filter -lpng16,$(FLTK_LDFLAGS)),)
FLTK_LDFLAGS := $(filter-out -lpng,$(FLTK_LDFLAGS))
endif
LDFLAGS += $(HOST_LDFLAGS) $(FLTK_LDFLAGS) $(HOST_LIBS)
# The checks load the system from this tree, wherever it is checked out, ahead
# of any other copy ASDF knows about, and keep their FASLs under build/.
LISP_ENV := CL_SOURCE_REGISTRY=$(CURDIR)/:$(CL_SOURCE_REGISTRY) ASDF_OUTPUT_TRANSLATIONS=$(CURDIR)/:$(CURDIR)/build/common-lisp-cache/

.PHONY: all native check check-headless check-display smoke layout-smoke widget-smoke awake-smoke font-smoke text-smoke input-smoke canvas-smoke demo layout-visual flat-theme-visual flat-theme-capture scrollbar-visual button-ellipsis-visual modern-widgets-visual clean
.PHONY: clipboard-smoke

all: native

native: $(BRIDGE)

$(BRIDGE): $(SOURCES) native/cl_fltk_bridge.hpp native/stock_icons.hpp $(STOCK_ICONS)
	mkdir -p build
	@set -e; temporary="$@.tmp.$$$$"; \
	trap 'rm -f "$$temporary"' EXIT; \
	$(CXX) $(CXXFLAGS) $(SOURCES) -o "$$temporary" $(LDFLAGS); \
	mv -f "$$temporary" "$@"

check: check-headless check-display

# The checks that need no display, and the ones that open windows. CI runs the
# two groups apart, so a new check joins the group it belongs to.
check-headless: smoke layout-smoke

check-display: widget-smoke awake-smoke font-smoke text-smoke input-smoke canvas-smoke

smoke: native
	$(LISP_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-load.lisp

layout-smoke:
	$(LISP_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-layout.lisp

widget-smoke: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-widgets.lisp

awake-smoke: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-awake.lisp

font-smoke: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-fonts.lisp

text-smoke: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-text.lisp

build/input-events$(suffix $(BRIDGE)): scripts/input-events.cpp $(BRIDGE)
	$(CXX) $(CXXFLAGS) $< $(abspath $(BRIDGE)) -o $@ $(LDFLAGS)

input-smoke: build/input-events$(suffix $(BRIDGE))
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-input.lisp --end-toplevel-options $(abspath $<)

canvas-smoke: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-canvas.lisp

build/clipboard-image$(suffix $(BRIDGE)): scripts/clipboard-image.cpp $(BRIDGE)
	$(CXX) $(CXXFLAGS) $< $(abspath $(BRIDGE)) -o $@ $(LDFLAGS)

clipboard-smoke: build/clipboard-image$(suffix $(BRIDGE))
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/smoke-clipboard.lisp --end-toplevel-options $(abspath $<)

demo: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load examples/demo.lisp --eval '(lightfast-demo:main)'

layout-visual: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load scripts/visual-layout.lisp

scrollbar-visual: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load scripts/visual-scrollbars.lisp

button-ellipsis-visual: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load scripts/visual-button-ellipsis.lisp

flat-theme-visual: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load scripts/visual-flat-theme.lisp

# The gallery rendered offscreen to build/visual-flat-theme.ppm, for a look at
# what FLTK draws without a compositor or a person at the screen.
flat-theme-capture: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --noinform --non-interactive --load scripts/visual-flat-theme.lisp --capture build/visual-flat-theme.ppm

modern-widgets-visual: native
	$(LISP_ENV) $(GUI_ENV) $(SBCL) --load scripts/visual-modern-widgets.lisp

clean:
	rm -rf build
