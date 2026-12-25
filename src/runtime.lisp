(in-package #:lightfast)

;;; Runtime widget operations, callbacks, collection helpers, drawing, and loop control.

(defun add-check-item (widget label &key checked)
  (%check-browser-add (widget-id widget) (cell-string label) (if checked 1 0))
  widget)

(defun apply-classic-theme ()
  "Give widgets created from now on the classic desktop look: gray bevels,
white fields, dark blue selection, no visible focus ring."
  (load-library)
  (%apply-classic-theme))

(defun apply-flat-theme (&key (background '(255 255 255))
                              (foreground '(0 0 0))
                              (selection foreground)
                              (label-font +font-helvetica+)
                              (label-size 12)
                              (text-font label-font)
                              (text-size label-size)
                              (mono-font 4))
  "Give widgets created from now on a flat look: one BACKGROUND for windows
and fields alike, FOREGROUND ink for text and every edge, SELECTION filling
selected and pressed states, hairline boxes in place of all bevels, and a
visible focus ring.

Colors are (RED GREEN BLUE) lists of 0 to 255. Fonts are numbers from
LOAD-FONT or the built-in constants; MONO-FONT is used by text displays,
editors, terminals and log browsers, defaulting to FLTK's Courier. Call this
before creating widgets: FLTK fixes a widget's box, colors and fonts at
creation, and the theme only supplies those defaults."
  (load-library)
  (destructuring-bind (background-red background-green background-blue) background
    (destructuring-bind (foreground-red foreground-green foreground-blue) foreground
      (destructuring-bind (selection-red selection-green selection-blue) selection
        (%apply-flat-theme background-red background-green background-blue
                           foreground-red foreground-green foreground-blue
                           selection-red selection-green selection-blue
                           label-font label-size text-font text-size mono-font))))
  nil)

(defun show (widget)
  (%window-show (widget-id widget))
  widget)

(defun hide (widget)
  (%window-hide (widget-id widget))
  widget)

(defun window-set-modal (widget enabled-p)
  "Whether WIDGET, a window, holds the floor while shown.

A modal window takes every click and key for itself; the application's other
windows wait. Set before the window is shown."
  (%window-set-modal (widget-id widget) (if enabled-p 1 0))
  widget)

(defun consume-event ()
  "Claim the key event now being handled, so the widget does not act on it.

Only meaningful inside a callback installed with :EVENT +EVENT-KEY+ on a text
editor or text display: those widgets offer every key to the application
first, and a key the application consumes never reaches the editor's own
bindings. A composer uses it to send on Ctrl+Enter while Enter still breaks
the line."
  (%event-consume))

(defun event-clicks ()
  "How many clicks the mouse event now being handled is into a series.

Zero for a single click, one for a double click. Meaningful only inside a
push or release callback."
  (%event-clicks))

(defun event-key ()
  "The key of the keyboard event now being handled, as FLTK numbers keys.

Meaningful only inside a callback. A text field whose callback runs on both a
change and Enter tells the two apart by it."
  (%event-key))

(defun take-focus (widget)
  "Give WIDGET the keyboard focus, so its callbacks see the keys."
  (%widget-take-focus (widget-id widget))
  widget)

(defparameter *callback-triggers*
  '((:never . 0) (:changed . 1) (:not-changed . 2) (:release . 4)
    (:release-always . 6) (:enter-key . 8) (:enter-key-always . 10))
  "FLTK's FL_WHEN_* bits by name.")

(defun set-when (widget &rest triggers)
  "Run WIDGET's callback on TRIGGERS: :CHANGED, :RELEASE, :ENTER-KEY and the
other FL_WHEN_* names. A text field asked for :CHANGED and :ENTER-KEY reports
every edit and also Enter, which EVENT-KEY then tells apart."
  (%widget-set-when (widget-id widget)
                    (reduce #'logior
                            (mapcar (lambda (trigger)
                                      (or (cdr (assoc trigger *callback-triggers*))
                                          (error "Unknown callback trigger ~S" trigger)))
                                    triggers)
                            :initial-value 0))
  widget)

(defun window-escape-closes (widget enabled-p)
  "Whether the Escape key closes WIDGET, a window, as FLTK has it do by default.

Right for a dialog, where Escape is Cancel; wrong for an application's main
window, where a key beside the number row is not the way to leave. With
ENABLED-P false the window swallows Escape and stays."
  (%window-set-escape-closes (widget-id widget) (if enabled-p 1 0))
  widget)

(defun capture-window (window path)
  "Render WINDOW offscreen and write its pixels to PATH as a binary PPM file.

The window must be shown and laid out. The capture comes from FLTK's own
drawing, so it does not depend on the compositor and works for a window that
is tiled, hidden behind another, or scrolled out of view. Convert the PPM with
any image tool. Signals an error when the window cannot be captured."
  (unless (plusp (%window-capture-ppm (widget-id window) (namestring path)))
    (error "Cannot capture window ~D to ~A." (widget-id window) path))
  path)

(defun window-cancel-close (widget)
  "Keep WIDGET, a window, open despite the close its callback is handling.

Only meaningful from inside a callback installed with :EVENT +EVENT-CLOSE+: the
close that fired it is abandoned rather than finished, which is how an
application asks about unsaved work before the window goes."
  (%window-cancel-close (widget-id widget))
  widget)

(defun set-size-range (widget &key min-width min-height max-width max-height)
  (%window-set-size-range (widget-id widget)
                          (or min-width 0)
                          (or min-height 0)
                          (or max-width 0)
                          (or max-height 0))
  widget)

(defun set-window-app-id (widget app-id)
  (%window-set-app-id (widget-id widget) (or app-id ""))
  widget)

(defun window-app-id (widget)
  (foreign-string (lambda ()
                    (%window-get-app-id (widget-id widget)))))

(defun resize-widget (widget &key x y width height)
  (refresh-geometry widget)
  (let* ((new-x      (if x
                         (+ (parent-origin-x (widget-parent widget)) x)
                         (widget-x widget)))
         (new-y      (if y
                         (+ (parent-origin-y (widget-parent widget)) y)
                         (widget-y widget)))
         (new-width  (or width (widget-width widget)))
         (new-height (or height (widget-height widget))))
    (unless (and (= new-x (widget-x widget))
                 (= new-y (widget-y widget))
                 (= new-width (widget-width widget))
                 (= new-height (widget-height widget)))
      (%widget-resize (widget-id widget)
                      new-x
                      new-y
                      new-width
                      new-height)
      (setf (widget-x widget)      new-x
            (widget-y widget)      new-y
            (widget-width widget)  new-width
            (widget-height widget) new-height))
    widget))

(defun redraw (widget)
  (%widget-redraw (widget-id widget))
  widget)

(defun destroy (widget)
  (plusp (%widget-destroy (widget-id widget))))

(defun label (widget)
  (foreign-string (lambda ()
                    (%widget-get-label (widget-id widget)))))

(defun (setf label) (label widget)
  (%widget-set-label (widget-id widget) (or label ""))
  label)

(defun value (widget)
  (foreign-string (lambda ()
                    (%widget-get-value (widget-id widget)))))

(defun (setf value) (value widget)
  (%widget-set-value (widget-id widget) (or value ""))
  value)

(defun set-stock-icon (widget icon-name)
  (%widget-set-stock-icon (widget-id widget) (stock-icon-name icon-name))
  widget)

(defun %on (widget event callback register)
  (let ((token (next-callback-token callback)))
    (unless (plusp (funcall register (widget-id widget) (cffi:callback callback-dispatch) token event))
      (remhash token *callback-registry*)
      (error "Unable to install FLTK callback for widget ~D." (widget-id widget)))
    widget))

(defun on (widget callback &key (event +event-activate+))
  "Call CALLBACK with WIDGET, EVENT and the legacy string payload."
  (%on widget event
       (lambda (id event value)
         (declare (ignore id))
         (refresh-geometry widget)
         (funcall callback widget event value))
       #'%widget-set-callback))

(defun on-resize (widget callback)
  (on widget
      (lambda (event-widget event value)
        (declare (ignore event value))
        (funcall callback event-widget))
      :event +event-resize+))

(defun on-action (widget callback &key (event +event-activate+))
  (on widget
      (lambda (event-widget event value)
        (declare (ignore event value))
        (funcall callback event-widget))
      :event event))

(defconstant +menu-item-invisible+ #x10
  "FLTK's FL_MENU_INVISIBLE: the item is not shown, but its shortcut fires.")
(defconstant +menu-item-toggle+ #x02
  "FLTK's FL_MENU_TOGGLE: the item shows a tick that the application keeps.")
(defconstant +menu-item-radio+ #x08
  "FLTK's FL_MENU_RADIO: the item shows a bullet, one of a group.")
(defconstant +menu-item-checked+ #x04
  "FLTK's FL_MENU_VALUE: the tick or bullet is on.")

(defun add-menu-item (menu path callback &key (shortcut 0) hidden radio toggle
                                              checked)
  "Add the item PATH to MENU, calling CALLBACK when chosen or when SHORTCUT is
pressed. HIDDEN adds an item that never shows: a second key for a command that
already has its line in the menu, since an item carries one shortcut. RADIO and
TOGGLE draw a bullet or a tick, CHECKED lit; the application keeps them true
with MENU-SET-ITEM-CHECKED, as FLTK leaves the state to it."
  (let ((token (next-callback-token
                (lambda (widget-id event value)
                  (declare (ignore event))
                  (funcall callback
                           (%make-widget widget-id (widget-kind menu))
                           value)))))
    (unless (plusp (%menu-add (widget-id menu)
                              path
                              shortcut
                              (cffi:callback callback-dispatch)
                              token
                              (logior (if hidden +menu-item-invisible+ 0)
                                      (if radio +menu-item-radio+ 0)
                                      (if toggle +menu-item-toggle+ 0)
                                      (if checked +menu-item-checked+ 0))))
      (remhash token *callback-registry*)
      (error "Unable to add FLTK menu item ~S." path))
    menu))

(defun menu-set-item-checked (menu path checked-p)
  "Light or clear the bullet or tick of MENU's item at PATH."
  (plusp (%menu-set-item-checked (widget-id menu) path (if checked-p 1 0))))

(defun menu-set-item-mode (menu path mode)
  (plusp (%menu-set-item-mode (widget-id menu) path mode)))

(defun menu-set-item-label (menu path label)
  "Rename MENU's item at PATH to LABEL, keeping its callback, shortcut and
flags. The item answers to its new path from then on, so keep the labels you
give: a recent-files list is a fixed set of items renamed as the list changes."
  (plusp (%menu-set-item-label (widget-id menu) path label)))

(defun add-item (widget label)
  (ecase (widget-kind widget)
    (#.+widget-choice+
     (%choice-add (widget-id widget) label))
    (#.+widget-input-choice+
     (%choice-add (widget-id widget) label))
    (#.+widget-scheme-choice+
     (%choice-add (widget-id widget) label))
    (#.+widget-browser+
     (%browser-add (widget-id widget) label))
    (#.+widget-file-browser+
     (%browser-add (widget-id widget) label))
    (#.+widget-check-browser+
     (%check-browser-add (widget-id widget) label 0))
    (#.+widget-tree+
     (%tree-add (widget-id widget) label)))
  widget)

(defun browser-set-scrollbars (widget mode)
  "Choose which scrollbars WIDGET, a browser, may show: :NONE, :VERTICAL,
:HORIZONTAL or :BOTH. A list meant to clip long lines wants :VERTICAL."
  (%browser-set-scrollbars (widget-id widget)
                           ;; FLTK: HORIZONTAL 1, VERTICAL 2, BOTH 3.
                           (ecase mode
                             (:none 0)
                             (:vertical 2)
                             (:horizontal 1)
                             (:both 3)))
  widget)

(defun browser-set-line-spacing (widget pixels)
  "Add PIXELS of space between the lines of WIDGET, a browser, so rows have
room above and below their text."
  (%browser-set-line-spacing (widget-id widget) pixels)
  widget)

(defun browser-select (widget index)
  (%browser-select (widget-id widget) index)
  widget)

(defun browser-set-column-widths (widget widths)
  (let ((count (length widths)))
    (if (plusp count)
        (cffi:with-foreign-object (array :int count)
          (loop for width in widths
                for index below count do
                  (setf (cffi:mem-aref array :int index)
                        (max 1 (truncate width))))
          (%browser-set-column-widths (widget-id widget) array count))
        (%browser-set-column-widths (widget-id widget) (cffi:null-pointer) 0)))
  widget)

(defun check-browser-count (widget)
  (%check-browser-count (widget-id widget)))

(defun check-browser-checked-count (widget)
  (%check-browser-checked-count (widget-id widget)))

(defun check-browser-checked-p (widget index)
  (plusp (%check-browser-checked (widget-id widget) index)))

(defun (setf check-browser-checked-p) (checked widget index)
  (%check-browser-set-checked (widget-id widget)
                              index
                              (if checked 1 0))
  checked)

(defun check-browser-check-all (widget)
  (%check-browser-check-all (widget-id widget))
  widget)

(defun check-browser-check-none (widget)
  (%check-browser-check-none (widget-id widget))
  widget)

(defun check-browser-text (widget index)
  (foreign-string (lambda ()
                    (%check-browser-text (widget-id widget) index))))

(defun check-browser-checked-items (widget)
  (loop for index below (check-browser-count widget)
        when (check-browser-checked-p widget index)
          collect (check-browser-text widget index)))

(defun file-browser-load (widget directory)
  (plusp (%file-browser-load (widget-id widget) (or directory "."))))

(defun file-browser-set-filter (widget pattern)
  (%file-browser-set-filter (widget-id widget) (or pattern ""))
  widget)

(defun file-browser-set-filetype (widget filetype)
  (%file-browser-set-filetype (widget-id widget)
                              (ecase filetype
                                (:files 0)
                                (:directories 1)))
  widget)

(defun popup-button-mask (buttons)
  (ecase buttons
    ((nil :none) 0)
    ((:left :button1) 1)
    ((:middle :button2) 2)
    ((:left-middle :button12) 3)
    ((:right :button3) 4)
    ((:left-right :button13) 5)
    ((:middle-right :button23) 6)
    ((:any :all :button123) 7)))

(defun menu-button-set-popup (widget buttons)
  (%menu-button-set-popup (widget-id widget) (popup-button-mask buttons))
  widget)

(defun tile-size-range
    (tile child &key (min-width 0) (min-height 0) max-width max-height)
  (%tile-size-range (widget-id tile)
                    (widget-id child)
                    min-width
                    min-height
                    (or max-width 0)
                    (or max-height 0))
  tile)

(defun init-sizes (widget)
  (%group-init-sizes (widget-id widget))
  widget)

(defun scrollbar-set-orientation (widget orientation)
  (%scrollbar-set-vertical (widget-id widget)
                           (ecase orientation
                             (:vertical 1)
                             (:horizontal 0)))
  widget)

(defun flex-set-orientation (widget orientation)
  (%flex-set-type (widget-id widget)
                  (ecase orientation
                    (:vertical 0)
                    (:column 0)
                    (:horizontal 1)
                    (:row 1)))
  widget)

(defun flex-set-gap (widget gap)
  (%flex-set-gap (widget-id widget) gap)
  widget)

(defun flex-set-margin (widget left top right bottom)
  (%flex-set-margin (widget-id widget) left top right bottom)
  widget)

(defun flex-fixed (widget child size)
  (%flex-fixed (widget-id widget) (widget-id child) size)
  widget)

(defun flex-layout (widget)
  (%flex-layout (widget-id widget))
  widget)

(defun clear (widget)
  (%widget-clear (widget-id widget))
  widget)

(defun copy-text (value)
  (load-library)
  (%copy-text (or value "")))

(defun paste-image (pathname callback)
  "Request the clipboard image as a PNG file at PATHNAME on the interface thread.

Return T if an image was requested, or NIL if the clipboard contains no image.
With NIL, no callback runs and the caller can continue ordinary text paste.
CALLBACK receives PATHNAME after a successful write, or NIL on a write or
conversion failure or after 30 seconds without delivery. It runs once on the
interface thread, possibly before this function returns. Keep errors within
the callback rather than unwinding through FLTK. The destination directory
must exist. A failed write can leave a partial file at PATHNAME."
  (check-type callback function)
  (load-library)
  (let ((token nil))
    (setf token
          (next-callback-token
           (lambda (widget-id event value)
             (declare (ignore widget-id event))
             (remhash token *callback-registry*)
             (funcall callback (and (plusp (length value)) pathname)))))
    (let ((accepted-p nil))
      (unwind-protect
           (setf accepted-p
                 (plusp (%paste-image (namestring pathname)
                                      (cffi:callback callback-dispatch) token)))
        (unless accepted-p
          (remhash token *callback-registry*)))
      accepted-p)))

(defvar *timeout-tokens* (make-hash-table)
  "Callback registry tokens owned by pending native timeout ids.")

(defun add-timeout (seconds callback &key repeat)
  "Run CALLBACK on the interface thread after SECONDS, repeating if REPEAT is true.
Release the callback on one-shot dispatch or removal. Keep callback errors within
Lisp rather than unwinding through FLTK."
  (load-library)
  (let ((token nil)
        (id nil))
    (unwind-protect
         (progn
           (setf token
                 (next-callback-token
                  (lambda (widget-id event value)
                    (declare (ignore widget-id event value))
                    (unless repeat
                      (remhash id *timeout-tokens*)
                      (remhash token *callback-registry*))
                    (funcall callback))))
           (setf id (%add-timeout (coerce seconds 'double-float)
                                 (if repeat 1 0)
                                 (cffi:callback callback-dispatch)
                                 token))
           (when (zerop id)
             (error "Unable to add FLTK timeout."))
           (setf (gethash id *timeout-tokens*) token)
           id)
      (unless (and id (plusp id))
        (remhash token *callback-registry*)))))

(defun remove-timeout (id)
  "Cancel timeout ID and release its callback. Return true if it was pending."
  (prog1 (plusp (%remove-timeout id))
    (let ((token (gethash id *timeout-tokens*)))
      (when token
        (remhash token *callback-registry*)
        (remhash id *timeout-tokens*)))))

(defun add-wakeup (callback)
  "Register CALLBACK to run on the interface thread whenever WAKE is called
with the returned id. WAKE may be called from any thread; wakes that arrive
before the callback has run are folded into one call. Call this on the
interface thread."
  (load-library)
  (let* ((token (next-callback-token
                 (lambda (widget-id event value)
                   (declare (ignore widget-id event value))
                   (funcall callback))))
         (id (%add-wakeup (cffi:callback callback-dispatch) token)))
    (when (zerop id)
      (remhash token *callback-registry*)
      (error "Unable to add FLTK wakeup."))
    id))

(defun wake (id)
  "Ask the interface thread to run the callback registered as ID. Safe to call
from any thread."
  (plusp (%wake id)))

(defun remove-wakeup (id)
  (plusp (%remove-wakeup id)))

(defun set-box (widget box)
  (%widget-set-box (widget-id widget) box)
  widget)

(defun set-label-size (widget size)
  (%widget-set-label-size (widget-id widget) size)
  widget)

(defun set-label-font (widget font)
  (%widget-set-label-font (widget-id widget) font)
  widget)

(defparameter *label-alignments*
  '((:center . 0) (:top . 1) (:bottom . 2) (:left . 4) (:right . 8)
    (:inside . 16) (:clip . 64) (:wrap . 128))
  "FLTK's FL_ALIGN_* bits by name.")

(defun set-label-align (widget &rest alignments)
  "Place WIDGET's label by ALIGNMENTS: :LEFT, :RIGHT, :TOP, :BOTTOM, :CENTER,
with :INSIDE to keep it within the widget, :WRAP to break long labels and
:CLIP to cut what does not fit. A label that reads like text wants
(:LEFT :INSIDE); FLTK centers by default."
  (%widget-set-label-align (widget-id widget)
                           (reduce #'logior
                                   (mapcar (lambda (alignment)
                                             (or (rest (assoc alignment *label-alignments*))
                                                 (error "Unknown label alignment ~S" alignment)))
                                           alignments)
                                   :initial-value 0))
  widget)

(defun set-label-color-rgb (widget &key red green blue)
  "Color WIDGET's label text; the theme's foreground is the default."
  (%widget-set-label-color-rgb (widget-id widget) red green blue)
  widget)

(defun set-tooltip (widget tooltip)
  (%widget-set-tooltip (widget-id widget) (or tooltip ""))
  widget)

(defun set-text-size (widget size)
  "Set the size of the text WIDGET shows or edits, as distinct from its label.

Reaches inputs, outputs, choices, menus, browsers, text displays and editors,
help views, terminals, charts and value fields."
  (%widget-set-text-size (widget-id widget) size)
  widget)

(defun set-text-font (widget font)
  "Set the face of the text WIDGET shows or edits to font number FONT.

FONT is a built-in number such as +FONT-HELVETICA+ or one returned by
LOAD-FONT. Reaches the same widgets as SET-TEXT-SIZE."
  (%widget-set-text-font (widget-id widget) font)
  widget)

(defun set-color-rgb (widget &key red green blue)
  (%widget-set-color-rgb (widget-id widget) red green blue)
  widget)

(defparameter *cursor-shapes*
  '((:default . 0) (:arrow . 35) (:cross . 66) (:wait . 76) (:insert . 77)
    (:hand . 31) (:help . 47) (:move . 27) (:none . 255)
    ;; Resize cursors, named for the edge or corner they pull.
    (:north-south . 78) (:west-east . 79)
    (:northwest-southeast . 80) (:northeast-southwest . 81)
    (:north . 70) (:north-east . 69) (:east . 49) (:south-east . 8)
    (:south . 9) (:south-west . 7) (:west . 36) (:north-west . 68))
  "Mouse cursor shapes, keyed by name, holding FLTK's own Fl_Cursor values.")

(defun cursor-shapes ()
  "Return every cursor shape name SET-CURSOR accepts."
  (mapcar #'first *cursor-shapes*))

(defun set-cursor (widget shape)
  "Show cursor SHAPE while the pointer is over WIDGET's window.

SHAPE is a name from CURSOR-SHAPES. FLTK scopes a cursor to a window rather
than to a widget, so this changes the cursor for everything in the same window,
and :DEFAULT puts it back. Signals an error for an unknown shape rather than
silently leaving the pointer as it was."
  (let ((code (rest (assoc shape *cursor-shapes*))))
    (unless code
      (error "Unknown cursor shape ~S; expected one of ~S."
             shape (cursor-shapes)))
    (%widget-set-cursor (widget-id widget) code)
    widget))

(defun draw-color-rgb (&key red green blue)
  (%draw-set-color-rgb red green blue))

(defun draw-font (&key (font 0) (size 12))
  (%draw-set-font font size))

(defun draw-line (x1 y1 x2 y2)
  (%draw-line x1 y1 x2 y2))

(defun draw-rect (x y width height)
  (%draw-rect x y width height))

(defun draw-filled-rect (x y width height)
  (%draw-filled-rect x y width height))

(defun draw-circle (x y radius)
  (%draw-circle x y radius))

(defun draw-filled-circle (x y radius)
  (%draw-filled-circle x y radius))

(defun stock-icon-name (icon-name)
  (etypecase icon-name
    (null "")
    (string icon-name)
    (symbol (string-downcase (symbol-name icon-name)))))

(defun draw-stock-icon (icon-name x y)
  "Draw the stock icon ICON-NAME, a keyword or string, with its corner at X, Y.

The same pictures the buttons wear, on a canvas: a node in a graph or a mark
beside a row can then carry the icon its button does, and the two read as one
thing."
  (%draw-stock-icon (stock-icon-name icon-name) x y))

(defun window-set-icon (widget icon-name)
  "Give WIDGET, a window, the stock icon ICON-NAME for its task-bar picture."
  (%window-set-icon (widget-id widget) (stock-icon-name icon-name))
  widget)

(defun draw-text (text x y &key (width 0) (height 0) (align 0))
  (%draw-text (or text "") x y width height align))

(defun draw-push-clip (x y width height)
  (%draw-push-clip x y width height))

(defun draw-pop-clip ()
  (%draw-pop-clip))

(defun draw-line-style (&key (width 0) dashed)
  "Draw the lines that follow WIDTH units thick, dashed when DASHED.

A width of zero is FLTK's hairline. The style holds until it is set again, so
a draw callback that changes it puts it back."
  (%draw-set-line-style width (if dashed 1 0)))

(defun draw-polygon (points &key filled)
  "Draw the closed outline through POINTS, a flat list X0 Y0 X1 Y1 and so on,
in the current color, or fill it when FILLED."
  (let ((count (floor (length points) 2)))
    (when (>= count 2)
      (cffi:with-foreign-object (buffer :int (* 2 count))
        (loop for value in points
              for index from 0 below (* 2 count)
              do (setf (cffi:mem-aref buffer :int index) (round value)))
        (%draw-polygon buffer count (if filled 1 0))))))

(defun draw-text-rotated (text angle x y)
  "Draw TEXT in the current font and color, turned ANGLE degrees
counterclockwise about the start of its baseline at X, Y."
  (%draw-text-rotated (or text "") angle x y))

(defun draw-clip-box (x y width height)
  "Return the part of the box X, Y, WIDTH, HEIGHT that is being drawn, as four
values, and as a fifth whether any of it is.

Inside a draw callback the clip is the region that asked to be redrawn, so a
canvas showing a long document draws only what falls inside these bounds."
  (cffi:with-foreign-objects ((clip-x :int) (clip-y :int) (clip-w :int) (clip-h :int))
    (let ((visible (%draw-clip-box x y width height clip-x clip-y clip-w clip-h)))
      (values (cffi:mem-ref clip-x :int)
              (cffi:mem-ref clip-y :int)
              (cffi:mem-ref clip-w :int)
              (cffi:mem-ref clip-h :int)
              (plusp visible)))))

(defun draw-dither (x y width height &key (step 3) (red 0) (green 0) (blue 0))
  "Fill the box with a one-bit dither: one opaque dot of the color RED, GREEN,
BLUE every STEP units, the ground showing between them.

The dots sit on a grid fixed to the window, so two fills that touch line up,
and stay square on a scaled display. STEP 3 reads as a medium tone, 5 as a
light one."
  (%draw-dither x y width height step red green blue))

(defun load-image (path)
  "Load the image file at PATH and return its handle, or NIL when FLTK cannot
read it. PNG, JPEG, GIF, BMP and SVG are told apart by their content.

Draw it with DRAW-IMAGE inside a draw callback and give it back with
RELEASE-IMAGE."
  (load-library)
  (let ((id (%image-load (namestring path))))
    (and (plusp id) id)))

(defun image-size (image)
  "Return IMAGE's own width and height in pixels as two values."
  (values (%image-width image) (%image-height image)))

(defun draw-image (image x y &key (width 0) (height 0))
  "Draw IMAGE with its top-left corner at X, Y, scaled to WIDTH by HEIGHT
units. A side left at zero is drawn at the image's own size. The image keeps
its full resolution, so it stays sharp on a scaled display."
  (%image-draw image x y width height))

(defun release-image (image)
  "Free IMAGE; its handle means nothing afterwards."
  (%image-release image)
  nil)

(defun redraw-region (widget x y width height)
  "Ask for the part of WIDGET at X, Y, WIDTH, HEIGHT, measured from its own
corner, to be drawn again, leaving the rest as it is.

A canvas reads the region back with DRAW-CLIP-BOX and draws only that."
  (%widget-redraw-region (widget-id widget) x y width height)
  widget)

(defun canvas-set-focusable (canvas focusable-p)
  "Whether CANVAS takes the keyboard focus when clicked. A canvas that only
shows things leaves the focus with the field the person is typing in."
  (%canvas-set-focusable (widget-id canvas) (if focusable-p 1 0))
  canvas)

(defun set-placeholder (widget text &key (font 0))
  "Show TEXT in FONT inside WIDGET, a text field or editor, while it is empty.
An empty or NIL TEXT removes the placeholder."
  (%widget-set-placeholder (widget-id widget) (or text "") font)
  widget)

(defmacro with-clip ((x y width height) &body body)
  `(progn
     (draw-push-clip ,x ,y ,width ,height)
     (unwind-protect
          (progn ,@body)
       (draw-pop-clip))))

(defun exact-double (number)
  "NUMBER as the double FLTK is handed, read as the decimal it was written as.

A single-float 0.1 widened bit for bit is 0.10000000149011612, and FLTK sizes a
value field's digits by its step: a slider stepped by that showed 0.3 as
0.300000000 and, in a box four digits wide, as a row of noughts. Rationalizing
first recovers the 1/10 the programmer meant."
  (coerce (rationalize number) 'double-float))

(defun set-range (widget minimum maximum)
  (%widget-set-range (widget-id widget)
                     (exact-double minimum)
                     (exact-double maximum))
  widget)

(defun set-step (widget step)
  (%widget-set-step (widget-id widget) (exact-double step))
  widget)

(defun quit ()
  "Close every window and make the event loop return.

On the interface thread this happens at once. Another thread may call it too
once ENABLE-THREAD-WAKEUPS has run: the quit is then handed to the interface
thread, which carries it out when it next wakes."
  (load-library)
  (%quit))

(defun run ()
  (%run))

(defun enable-thread-wakeups ()
  "Prepare FLTK so that AWAKE may be called from any thread.

Call this once on the thread that will run the event loop, before RUN or the
first WAIT. FLTK's own rule applies afterwards: only that thread touches
widgets; other threads hand their work over and call AWAKE."
  (load-library)
  (%enable-thread-wakeups))

(defun wait-for-event ()
  "Block until FLTK has handled an event, a timer, or an AWAKE, and return
true while any window is still open. Unlike WAIT with a timeout, a return
means something happened."
  (plusp (%wait-for-event)))

(defun run-with-idle (function)
  "Run the event loop until the last window closes or QUIT is called, calling
FUNCTION with no arguments before the first wait and after every wakeup.

This is the loop for an application fed by other threads: they push work and
call AWAKE, FUNCTION drains the work on this thread, and FLTK sleeps in
between instead of polling."
  (loop
    (funcall function)
    (unless (wait-for-event)
      (return)))
  nil)

(defun awake ()
  "Wake the event loop from another thread so that a pending WAIT returns.

Pair it with a queue the event-loop thread drains: a worker pushes a result,
calls AWAKE, and the loop picks it up without polling on a timer."
  (%awake))

(defun check ()
  (%check))

(defun wait (&optional (seconds 0.0d0))
  (%wait (coerce seconds 'double-float)))
