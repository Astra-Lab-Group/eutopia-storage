;;; eutopia-attachment — a reference, not a payload.
;;;
;;; Written from docs/attachment.md.
;;;
;;; "Content is admitted before it is referenced." Three checks: the declared type is
;;; recognised, the size is within the limit, and the bytes match the declared type. The third
;;; is the one that matters: trusting the declared type is how a validator becomes a bypass.

(define-module (eutopia attachment)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:use-module (eutopia cordis)
  #:use-module (ice-9 textual-ports)
  #:use-module (eutopia storage)
  #:export (component-provides component-version attachment-service attachment-effect-body
            attachment-admit attachment-read attachment-ref attachment-configure
            attachment-digest
            ;; keyword forms
            content media-type limit root))

(define-syntax content
  (syntax-rules () ((_ value) (list 'content value))))
(define-syntax media-type
  (syntax-rules () ((_ value) (list 'media-type value))))
(define-syntax limit
  (syntax-rules () ((_ value) (list 'limit value))))
(define-syntax root
  (syntax-rules () ((_ value) (list 'root value))))

(define (field fields k)
  "A field's value.

   A caller may pass every field as one alist or as several: the shapes are the
   same record, and which one was written should not be a thing a caller has to
   get right for the call to be understood."
  (let ((p (assq k fields)))
    (and p
         (if (and (pair? (cdr p)) (list? (cdr p))) (cadr p) (cdr p)))))

(define (flatten-fields fields)
  "Every field list a caller passed, as one alist."
  (append-map (lambda (f) (if (and (pair? f) (pair? (car f))) f (list f)))
              fields))

(define *root* "/var/lib/eutopia/attachments")
(define *limit* 26214400)   ; 25 MiB per attachment

;; Magic bytes. A declared type that disagrees with what the bytes say is refused, not warned
;; about.
(define (sniff bytes)
  (cond
   ((< (string-length bytes) 4) 'unknown)
   ((string=? (substring bytes 0 4) "\x89PNG") 'image/png)
   ((string=? (substring bytes 0 2) "\xff\xd8") 'image/jpeg)
   ((string=? (substring bytes 0 4) "%PDF") 'application/pdf)
   (else 'unknown)))

(define (attachment-configure . fields)
  (let ((r (field fields 'root)) (l (field fields 'limit)))
    (when r (set! *root* r))
    (when l (set! *limit* l))
    (list *root* *limit*)))

(define (attachment-digest bytes)
  "A digest answers one question: are these the bytes the sender meant to send. It is not a
   storage key."
  (number->string (string-hash bytes) 16))

(define (attachment-admit . fields)
  "Admit content before it is referenced. Returns a reference or a refusal naming the check
   that failed."
  (let* ((fields (flatten-fields fields))
         (c (field fields 'content))
         (declared (field fields 'media-type)))
    (cond
     ((not declared)
      (list 'refused 'no-media-type))
     ((not (memq declared '(image/png image/jpeg application/pdf text/plain)))
      (list 'refused 'unrecognised-media-type declared))
     ((> (string-length c) *limit*)
      (list 'refused 'too-large *limit* (string-length c)))
     ((and (memq declared '(image/png image/jpeg application/pdf))
           (not (eq? declared (sniff c))))
      ;; "A file declared as an image but containing something else is either a mistake or an
      ;; attempt; in both cases the harness must not pass it on."
      (list 'refused 'content-does-not-match-type declared (sniff c)))
     (else
      (let* ((d (attachment-digest c))
             ;; "Two messages carrying identical bytes carry two attachments." The digest is
             ;; recorded, not used as the key.
             (i (string-append "att-" (number->string (get-internal-real-time)) "-"
                               (number->string (random 1000000))))
             (p (string-append *root* "/" i)))
        (when (not (file-exists? *root*)) (mkdir-p *root*))
        (call-with-output-file p
          (lambda (port) (display c port) (force-output port)))
        (list 'attachment-ref
              (list 'id i)
              (list 'media-type declared)
              (list 'bytes (string-length c))
              (list 'digest d)))))))

(define (attachment-ref . fields)
  (let ((i (field fields 'id)))
    (and i (let ((p (string-append *root* "/" i)))
             (and (file-exists? p) p)))))

(define (attachment-read . fields)
  "Read the bytes back, and check the digest: a mismatch on read is an error."
  (let* ((i (field fields 'id))
         (expected (field fields 'digest))
         (p (attachment-ref (list 'id i))))
    (cond
     ((not p) (error "attachment: unknown reference " i))
     (else
      (let ((bytes (call-with-input-file p (lambda (port) (get-string-all port)))))
        (when (and expected (not (string=? expected (attachment-digest bytes))))
          (error "attachment: the bytes at " i " do not match the digest"))
        bytes)))))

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

(define (component-provides) '(eutopia-attachment))
(define (component-version) "0.1.0")

(define (attachment-service)
  "What a consumer of this component may call."
  (list 'service
        (cons 'admit attachment-admit)
        (cons 'read attachment-read)
        (cons 'ref attachment-ref)
        (cons 'configure attachment-configure)
        (cons 'digest attachment-digest)))

(define (attachment-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-attachment (attachment-service)))
