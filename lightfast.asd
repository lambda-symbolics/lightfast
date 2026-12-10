(asdf:defsystem #:lightfast
  :description "Common Lisp bindings for FLTK 1.4 with additional layouting functionality"
  :author "Lukas Hozda"
  :license "MIT"
  :depends-on (#:cffi)
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "package")
     (:file "bridge")
     (:file "core")
     (:file "runtime")
     (:file "input")
     (:file "fonts")
     (:file "text")
     (:file "widgets")
     (:file "geometry")
     (:file "layout-engine")
     (:module "constructors"
      :serial t
      :components
      ((:file "basics")
       (:file "buttons")
       (:file "text")
       (:file "choices")
       (:file "values")
       (:file "widgets")))
     (:file "tables")
     (:file "layout")
     (:file "dialogs")))))
