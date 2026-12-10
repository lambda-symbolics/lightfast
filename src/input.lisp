(in-package #:lightfast)

(defstruct key-event
  "A key press with a native code, modifier state and typed text."
  (code 0 :type integer)
  (state 0 :type integer)
  (text "" :type string))

(defstruct pointer-event
  "A pointer event with widget-relative coordinates, button, wheel deltas and modifier state."
  (x 0 :type integer)
  (y 0 :type integer)
  (button 0 :type integer)
  (dx 0 :type integer)
  (dy 0 :type integer)
  (state 0 :type integer))

(defparameter *named-key-codes*
  '(:escape #xff1b :enter #xff0d :keypad-enter #xff8d :tab #xff09 :backspace #xff08 :delete #xffff
    :up #xff52 :down #xff54 :left #xff51 :right #xff53 :home #xff50 :end #xff57
    :page-up #xff55 :page-down #xff56)
  "Names for FLTK navigation and editing keys.")

(defun key-event-key (event)
  "Return a named key as a keyword, a printable ASCII key as a lowercase character, or NIL."
  (let ((code (key-event-code event)))
    (or (loop for (name value) on *named-key-codes* by #'cddr
              when (= value code) return name)
        (and (<= 32 code 126) (char-downcase (code-char code))))))

(defun key-event-character (event)
  "Return the character EVENT entered if its text contains exactly one character."
  (let ((text (key-event-text event)))
    (and (= (length text) 1) (char text 0))))

(defun key-event-shift-p (event)
  "Return true if Shift was held during EVENT."
  (logtest +modifier-shift+ (key-event-state event)))

(defun key-event-control-p (event)
  "Return true if Control was held during EVENT."
  (logtest +modifier-control+ (key-event-state event)))

(defun key-event-alt-p (event)
  "Return true if Alt (Option on macOS) was held during EVENT."
  (logtest +modifier-alt+ (key-event-state event)))

(defun key-event-command-p (event)
  "Return true if the platform command modifier was held during EVENT."
  (logtest +modifier-command+ (key-event-state event)))

(defun %key-event-snapshot ()
  (cffi:with-foreign-objects ((code :int) (state :int) (length :int))
    (let* ((text (%key-event code state length))
           (bytes (cffi:mem-ref length :int)))
      (make-key-event :code (cffi:mem-ref code :int)
                      :state (cffi:mem-ref state :int)
                      :text (if (or (cffi:null-pointer-p text) (not (plusp bytes)))
                                ""
                                (cffi:foreign-string-to-lisp text :count bytes :encoding :utf-8))))))

(defun %pointer-event-snapshot (widget-id)
  (cffi:with-foreign-objects ((x :int) (y :int) (button :int) (dx :int) (dy :int) (state :int))
    (when (plusp (%pointer-event widget-id x y button dx dy state))
      (make-pointer-event :x (cffi:mem-ref x :int)
                          :y (cffi:mem-ref y :int)
                          :button (cffi:mem-ref button :int)
                          :dx (cffi:mem-ref dx :int)
                          :dy (cffi:mem-ref dy :int)
                          :state (cffi:mem-ref state :int)))))

(defun on-input (widget callback &key (event +event-key+))
  "Install CALLBACK for a key or pointer EVENT. Call it with WIDGET, EVENT and a snapshot.

The snapshot is a KEY-EVENT for +EVENT-KEY+ or a POINTER-EVENT for push, drag,
release, wheel, enter, move and leave. Call CONSUME-EVENT in the callback where
supported by the widget. Each event has one callback, whether set by ON or ON-INPUT."
  (%on widget event
       (lambda (id event value)
         (declare (ignore value))
         (let ((snapshot (if (= event +event-key+)
                             (%key-event-snapshot)
                             (%pointer-event-snapshot id))))
           (when snapshot
             (refresh-geometry widget)
             (funcall callback widget event snapshot))))
       #'%widget-set-input-callback))
