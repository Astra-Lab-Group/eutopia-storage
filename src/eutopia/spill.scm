;;; eutopia-spill — a value too large for the context becomes a locator and a hint.
;;;
;;; Written from docs/spill.md.
;;;
;;; "The interface is `save` and nothing else, plus a resolve for a retrieval. Deciding what to
;;; save is a caller's job; this component stores and returns."

(define-module (eutopia spill)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:use-module (eutopia cordis)
  #:use-module (ice-9 textual-ports)
  #:use-module (eutopia storage)
  #:export (component-provides component-version spill-service spill-effect-body
            spill-save spill-ref spill-resolve spill-configure
            ;; keyword forms
            value label id retrieval root))

(define-syntax value
  (syntax-rules () ((_ value) (list 'value value))))
(define-syntax label
  (syntax-rules () ((_ value) (list 'label value))))
(define-syntax id
  (syntax-rules () ((_ value) (list 'id value))))
(define-syntax retrieval
  (syntax-rules () ((_ value) (list 'retrieval value))))
(define-syntax root
  (syntax-rules () ((_ value) (list 'root value))))

(define (field fields k)
  (let ((p (assq k fields)))
    (and p (cadr p))))

(define *root* "/var/lib/eutopia/spill")
;; id -> the path holding it. A handle that a later turn cannot resolve is worse than no
;; handle, so the locator is a name on disk, not an offset in memory.
(define *index* '())

(define (spill-configure . fields)
  (let ((r (field fields 'root)))
    (when r (set! *root* r))
    *root*))

(define (make-id)
  "A handle stable across a restart: derived from the clock and a counter, not from memory
   layout."
  (string-append "spill-" (number->string (get-internal-real-time)) "-"
                 (number->string (random 1000000))))

(define (spill-save . fields)
  "Save VALUE and return a reference: id, bytes, label, and how to retrieve it."
  (let* ((v (field fields 'value))
         (l (field fields 'label))
         (i (make-id))
         (p (string-append *root* "/" i ".scm"))
         (text (if (string? v) v (format #f "~s" v))))
    (mkdir-p *root*)
    (call-with-output-file p
      (lambda (port) (display text port) (force-output port)))
    (set! *index* (cons (cons i p) *index*))
    (list 'spill-ref
          (list 'id i)
          (list 'bytes (string-length text))
          (list 'label l)
          ;; "A hint names the operation and the arguments that retrieve it, produced by
          ;; whoever knows the toolset."
          (list 'retrieval
                (string-append "Read the first 200 lines with the fs tool at " p)))))

(define (spill-ref . fields)
  (let ((i (field fields 'id)))
    (cond
     ((assoc i *index*) (cdr (assoc i *index*)))
     ;; A handle recorded on disk but not in this process's index is still valid: the index is
     ;; a cache of the naming, and the naming itself is the file name.
     ((file-exists? (string-append *root* "/" i ".scm"))
      (string-append *root* "/" i ".scm"))
     (else #f))))

(define (spill-resolve . fields)
  "Return the value, or an error distinguishing unknown from expired."
  (let* ((i (field fields 'id))
         (p (spill-ref (id i))))
    (cond
     ((not p) (error "spill: unknown handle " i))
     ((not (file-exists? p)) (error "spill: the handle " i " has expired"))
     (else (call-with-input-file p (lambda (port) (get-string-all port)))))))

(define (mkdir-p path)
  "Create PATH and every parent that does not exist. Idempotent: an existing directory is not
   an error, because a caller asking for a directory it already has is not a failure."
  (let loop ((parts (string-split path #\/)) (built ""))
    (for-each (lambda (part)
                (when (not (string=? part ""))
                  (set! built (string-append built "/" part))
                  (when (not (file-exists? built))
                    (mkdir built))))
              parts)
    #t))

;; ---------------------------------------------------------------------------
;; The component
;; ---------------------------------------------------------------------------

(define (component-provides) '(eutopia-spill))
(define (component-version) "0.1.0")

(define (spill-service)
  "What a consumer of this component may call."
  (list 'service
        (cons 'save spill-save)
        (cons 'ref spill-ref)
        (cons 'resolve spill-resolve)
        (cons 'configure spill-configure)))

(define (spill-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-spill (spill-service)))
