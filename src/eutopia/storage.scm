;;; eutopia-storage — a registry of named backends, and the lookup consumers use.
;;;
;;; Written from docs/storage.md.
;;;
;;; "The hub performs no I/O. A backend owns the medium; a deployment changes medium by
;;; registering a backend." That is the whole of this component: a table and a lookup.

(define-module (eutopia storage)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:use-module (eutopia cordis)
  #:export (component-provides component-version storage-service storage-effect-body
            storage-register storage-lookup storage-list storage-unregister
            storage-domain-open
            domain-read domain-write domain-delete domain-list domain-listen
            make-json-backend backend-read backend-write backend-delete backend-list
            ;; keyword forms
            name backend root unit key value on-change))

(define-syntax name
  (syntax-rules () ((_ value) (list 'name value))))
(define-syntax backend
  (syntax-rules () ((_ value) (list 'backend value))))
(define-syntax root
  (syntax-rules () ((_ value) (list 'root value))))
(define-syntax unit
  (syntax-rules () ((_ value) (list 'unit value))))
(define-syntax key
  (syntax-rules () ((_ value) (list 'key value))))
(define-syntax value
  (syntax-rules () ((_ v) (list 'value v))))
(define-syntax on-change
  (syntax-rules () ((_ value) (list 'on-change value))))

(define (field fields k)
  (let ((p (assq k fields)))
    (and p (cadr p))))

;; ---------------------------------------------------------------------------
;; The hub
;; ---------------------------------------------------------------------------

;; name -> backend. A second registration of the same name replaces the first: "That is how a
;; deployment overrides a default: it registers under the same name."
(define *backends* '())

(define (storage-register . fields)
  (let ((n (field fields 'name))
        (b (field fields 'backend)))
    (when (not n) (error "storage: a backend needs a name"))
    (when (not b) (error "storage: a registration needs a backend"))
    (set! *backends* (cons (cons n b) (remove (lambda (p) (eq? (car p) n)) *backends*)))
    n))

(define (storage-lookup . fields)
  "Return the backend registered under NAME, or #f. The hub does not touch what it returns."
  (let ((n (field fields 'name)))
    (let ((hit (assq n *backends*)))
      (and hit (cdr hit)))))

(define (storage-list)
  (map car (reverse *backends*)))

(define (storage-unregister . fields)
  (let ((n (field fields 'name)))
    (set! *backends* (remove (lambda (p) (eq? (car p) n)) *backends*))
    #t))

;; ---------------------------------------------------------------------------
;; A medium: files, one blob per unit, published by rename
;; ---------------------------------------------------------------------------

;; "A backend reads and writes whole units. The interface has no query language, no partial
;; update and no transaction."
(define (make-json-backend . fields)
  (let ((r (field fields 'root)))
    (when (not r) (error "storage: a backend needs a root"))
    (vector 'json-backend r)))

(define (backend-root b) (vector-ref b 1))

(define (unit-path b u)
  (string-append (backend-root b) "/" (symbol->string u) ".scm"))

(define (backend-write b . fields)
  "Write one unit whole. Atomic publication: a reader sees the old value or the new one."
  (let* ((u (field fields 'unit))
         (v (field fields 'value))
         (p (unit-path b u))
         (tmp (string-append p ".tmp")))
    (call-with-output-file tmp
      (lambda (port) (write v port) (newline port) (force-output port)))
    (rename-file tmp p)
    p))

(define (backend-read b . fields)
  "Read one unit, or #f when it does not exist."
  (let ((p (unit-path b (field fields 'unit))))
    (and (file-exists? p)
         (call-with-input-file p (lambda (port) (read port))))))

(define (backend-delete b . fields)
  "Removing a record is an operation, not a rewrite of everything."
  (let ((p (unit-path b (field fields 'unit))))
    (when (file-exists? p) (delete-file p))
    #t))

(define (backend-list b)
  "Named enumeration: what units exist."
  (let ((dir (opendir (backend-root b))))
    (let loop ((acc '()))
      (let ((n (readdir dir)))
        (cond
         ((eof-object? n) (closedir dir)
          (sort (reverse acc) (lambda (a c) (string<? (symbol->string a) (symbol->string c)))))
         ((string-suffix? ".scm" n)
          (loop (cons (string->symbol (string-drop-right n 4)) acc)))
         (else (loop acc)))))))

;; ---------------------------------------------------------------------------
;; A domain
;; ---------------------------------------------------------------------------

;; A domain is what a consumer depends on. "A consumer names a domain; it never names a
;; backend." So a domain is opened with a backend, and everything a consumer touches is the
;; domain.
(define (storage-domain-open . fields)
  "Open a domain over the backend registered under NAME."
  (let ((n (field fields 'name)))
    (let ((b (storage-lookup (name n))))
      (when (not b)
        (error "storage: no backend named " n))
      (vector 'domain n b '() ))))

(define (domain-backend d) (vector-ref d 2))
(define (domain-listeners d) (vector-ref d 3))
(define (domain-add-listener! d cb)
  (vector-set! d 3 (cons cb (vector-ref d 3))))

(define (domain-read d . fields)
  (backend-read (domain-backend d) (unit (field fields 'unit))))

(define (domain-write d . fields)
  "Write, then emit a change naming the unit and the record's key — not the value: listeners
   re-read, they do not accumulate copies."
  (let ((u (field fields 'unit))
        (k (field fields 'key))
        (v (field fields 'value)))
    (backend-write (domain-backend d) (unit u) (value v))
    (for-each (lambda (cb) (cb (list 'changed (list 'unit u) (list 'key k))))
              (domain-listeners d))
    v))

(define (domain-delete d . fields)
  (backend-delete (domain-backend d) (unit (field fields 'unit))))

(define (domain-list d)
  (backend-list (domain-backend d)))

(define (domain-listen d . fields)
  "Register a listener. A change notification names the unit and the key."
  (let ((cb (field fields 'on-change)))
    (domain-add-listener! d cb)
    #t))

;; ---------------------------------------------------------------------------
;; The component
;; ---------------------------------------------------------------------------

(define (component-provides) '(eutopia-storage))
(define (component-version) "0.1.0")

(define (storage-service)
  "What a consumer of this component may call."
  (list 'service
        (cons 'register storage-register)
        (cons 'lookup storage-lookup)
        (cons 'list storage-list)
        (cons 'unregister storage-unregister)
        (cons 'domain-open storage-domain-open)))

(define (storage-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-storage (storage-service)))
