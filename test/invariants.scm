;;; The storage layer's four components, as assertions.
;;;
;;; Every assertion is written from a clause of one of the documents in docs/: storage.md
;;; (the hub, a backend, a domain), spill.md, attachment.md, workspace.md.
;;;
;;; Where an assertion and a document disagree, the document is right and the assertion is the
;;; bug.

(use-modules (srfi srfi-1)
             (ice-9 format))

(define passed 0)
(define failed 0)
(define reported '())

(define (exports? module name)
  "Whether a consumer importing MODULE can reach NAME.

   The module's own bindings include private definitions, so an operation behind a
   component's key would still answer yes. The interface is what an export list decides,
   and a name declared there but never defined is present and unbound."
  (catch #t
    (lambda ()
      (let* ((iface (resolve-interface module))
             (v (module-variable iface name)))
        (and v (variable-bound? v) #t)))
    (lambda (key . args) #f)))

(define (need component module names)
  "Fail once per component, naming every export it is missing."
  (let ((missing (filter (lambda (n) (not (exports? module n))) names)))
    (if (null? missing)
        #t
        (begin
          (unless (memq component reported)
            (set! reported (cons component reported))
            (format #t "FAIL ~a is missing ~a~%" component (string-join missing ", ")))
          #f))))

;; A macro, not a procedure: an assertion body that raises must be evaluated inside the
;; handler, and a procedure call would evaluate its argument first.
(define-syntax check-that
  (syntax-rules ()
    ((_ name body)
     (let ((ok (catch #t (lambda () body)
                       (lambda (key . args)
                         (format #t "     raised: ~s ~s~%" key args)
                         #f))))
       (cond
        (ok (set! passed (+ passed 1)) (format #t "ok   ~a~%" name))
        (else (set! failed (+ failed 1)) (format #t "FAIL ~a~%" name)))))))

;; the keyword forms are (key value) pairs
(define (field k v) (list k v))

;;; ===========================================================================
;;; storage.md — the hub, a backend, a domain
;;; ===========================================================================

;; storage.md: "The hub performs no I/O." and "A second registration of the same name replaces
;; the first. That is how a deployment overrides a default."
(check-that "a second registration under the same name replaces the first"
  (if (need "eutopia-storage" '(eutopia storage)
           '(storage-register storage-lookup storage-list make-json-backend))
      (let* ((s (resolve-module '(eutopia storage)))
             (register (module-ref s 'storage-register))
             (lookup (module-ref s 'storage-lookup))
             (list* (module-ref s 'storage-list))
             (mk (module-ref s 'make-json-backend)))
        (register (field 'name 'mem) (field 'backend (mk (field 'root "/tmp/es-a"))))
        (register (field 'name 'mem) (field 'backend (mk (field 'root "/tmp/es-b"))))
        (and (equal? (lookup (field 'name 'mem)) (mk (field 'root "/tmp/es-b")))
             ;; Registration replaced rather than appended.
             (= 1 (length (filter (lambda (n) (eq? n 'mem)) (list*))))))
      #f))

;; storage.md: "A backend reads and writes whole units" and "A failed write leaves the previous
;; value. The backend is required to publish atomically."
(check-that "a backend publishes a whole unit, and a failed write leaves the previous value"
  (if (need "eutopia-storage" '(eutopia storage)
           '(make-json-backend backend-read backend-write backend-delete backend-list))
      (let* ((s (resolve-module '(eutopia storage)))
             (mk (module-ref s 'make-json-backend))
             (write* (module-ref s 'backend-write))
             (read* (module-ref s 'backend-read))
             (delete* (module-ref s 'backend-delete))
             (list* (module-ref s 'backend-list))
             (root "/tmp/es-backend")
             (b (mk (field 'root root))))
        (when (file-exists? root)
          (for-each (lambda (p) (delete-file p))
                    (map (lambda (u) (string-append root "/" (symbol->string u) ".scm"))
                         (list*  b))))
        (when (not (file-exists? root)) (mkdir root))
        (write* b (field 'unit 'records) (field 'value '((a . 1))))
        (let ((first (read* b (field 'unit 'records))))
          (write* b (field 'unit 'records) (field 'value '((a . 2))))
          (and (equal? '((a . 1)) first)
               (equal? '((a . 2)) (read* b (field 'unit 'records)))
               ;; Enumeration names what exists.
               (equal? '(records) (list* b))
               ;; Deletion is an operation.
               (begin (delete* b (field 'unit 'records))
                      (not (file-exists? (string-append root "/records.scm")))))))
      #f))

;; storage.md: "A change notification names the unit and the record's key, not the value."
(check-that "a domain emits the unit and key, and not the value"
  (if (need "eutopia-storage" '(eutopia storage)
           '(storage-register storage-domain-open domain-write domain-listen make-json-backend))
      (let* ((s (resolve-module '(eutopia storage)))
             (register (module-ref s 'storage-register))
             (mk (module-ref s 'make-json-backend))
             (open* (module-ref s 'storage-domain-open))
             (write* (module-ref s 'domain-write))
             (listen (module-ref s 'domain-listen))
             (root "/tmp/es-domain"))
        (when (not (file-exists? root)) (mkdir root))
        (register (field 'name 'json) (field 'backend (mk (field 'root root))))
        (let ((d (open* (field 'name 'json)))
              (seen '()))
          (listen d (field 'on-change (lambda (note) (set! seen (cons note seen)))))
          (write* d (field 'unit 'records) (field 'key 'r1) (field 'value "secret-value"))
          (let ((note (car seen)))
            ;; The notification carries the unit and the key; the value is absent.
            (and (equal? (cadr (assoc 'unit (cdr note))) 'records)
                 (equal? (cadr (assoc 'key (cdr note))) 'r1)
                 (not (string-contains (format #f "~s" note) "secret-value"))))))
      #f))

;;; ===========================================================================
;;; spill.md — a locator and a hint, not a truncation marker
;;; ===========================================================================

;; spill.md: "A spilled value becomes a locator and a hint" and "The locator is stable across a
;; restart. A handle that a later turn cannot resolve is worse than no handle."
(check-that "a spill returns a locator that resolves after the process forgets it"
  (if (need "eutopia-spill" '(eutopia spill)
           '(spill-save spill-resolve spill-configure))
      (let* ((sp (resolve-module '(eutopia spill)))
             (save (module-ref sp 'spill-save))
             (resolve* (module-ref sp 'spill-resolve))
             (configure (module-ref sp 'spill-configure)))
        (configure (field 'root "/tmp/es-spill"))
        (let* ((content (make-string 40000 #\z))
               (ref (save (field 'value content) (field 'label "a big result")))
               (id (cadr (assoc 'id (cdr ref))))
               (path (cadr (assoc 'retrieval (cdr ref)))))
          (and (equal? 40000 (cadr (assoc 'bytes (cdr ref))))
               (equal? "a big result" (cadr (assoc 'label (cdr ref))))
               ;; The hint names an operation and a path, not "it is elsewhere".
               (string-contains path "Read the first 200 lines")
               (equal? content (resolve* (field 'id id))))))
      #f))

;; spill.md: "Expired and unknown are different answers."
(check-that "an expired handle and an unknown handle are distinguishable"
  (if (need "eutopia-spill" '(eutopia spill) '(spill-save spill-resolve spill-configure))
      (let* ((sp (resolve-module '(eutopia spill)))
             (save (module-ref sp 'spill-save))
             (resolve* (module-ref sp 'spill-resolve))
             (configure (module-ref sp 'spill-configure)))
        (configure (field 'root "/tmp/es-spill2"))
        (let* ((ref (save (field 'value "x") (field 'label "y")))
               (id (cadr (assoc 'id (cdr ref))))
               (path (string-append "/tmp/es-spill2/" id ".scm")))
          (delete-file path)
          (let ((expired (catch #t (lambda () (resolve* (field 'id id)) (list 'no-error))
                                (lambda (key . args) args)))
                (unknown (catch #t (lambda () (resolve* (field 'id "spill-never")) (list 'no-error))
                                (lambda (key . args) args))))
            (and (not (equal? expired unknown))))))
      #f))

;;; ===========================================================================
;;; attachment.md — a reference, and admission before reference
;;; ===========================================================================

;; attachment.md: "Content is admitted before it is referenced" and "The third check is the one
;; that matters."
(check-that "an attachment whose bytes disagree with its declared type is refused"
  (if (need "eutopia-attachment" '(eutopia attachment)
           '(attachment-admit attachment-configure attachment-read))
      (let* ((a (resolve-module '(eutopia attachment)))
             (admit (module-ref a 'attachment-admit))
             (configure (module-ref a 'attachment-configure))
             (read* (module-ref a 'attachment-read)))
        (configure (field 'root "/tmp/es-att") (field 'limit 1024))
        (let ((lying (admit (field 'content "not a png at all")
                            (field 'media-type 'image/png)))
              (honest (admit (field 'content "\x89PNG\r\n\x1a\nrest")
                             (field 'media-type 'image/png)))
              (huge (admit (field 'content (make-string 2000 #\a))
                           (field 'media-type 'text/plain))))
          (and ;; Declared image, other bytes: refused.
           (eq? (car lying) 'refused)
           (eq? (car honest) 'attachment-ref)
           ;; Over the limit: refused, naming the limit and the size.
           (eq? (car huge) 'refused)
           (equal? (caddr huge) 1024)
           (equal? (cadddr huge) 2000)
           ;; And what was admitted reads back.
           (equal? "\x89PNG\r\n\x1a\nrest"
                   (read* (field 'id (cadr (assoc 'id (cdr honest)))))))))
      #f))

;; attachment.md: "Two messages carrying identical bytes carry two attachments." The digest is
;; recorded, and is not the storage key.
(check-that "identical bytes yield two attachments"
  (if (need "eutopia-attachment" '(eutopia attachment)
           '(attachment-admit attachment-configure))
      (let* ((a (resolve-module '(eutopia attachment)))
             (admit (module-ref a 'attachment-admit))
             (configure (module-ref a 'attachment-configure)))
        (configure (field 'root "/tmp/es-att2") (field 'limit 1024))
        (let ((one (admit (field 'content "same") (field 'media-type 'text/plain)))
              (two (admit (field 'content "same") (field 'media-type 'text/plain))))
          (and (equal? (cadr (assoc 'digest (cdr one)))
                       (cadr (assoc 'digest (cdr two))))
               ;; Same digest, different identity.
               (not (equal? (cadr (assoc 'id (cdr one)))
                            (cadr (assoc 'id (cdr two))))))))
      #f))

;;; ===========================================================================
;;; workspace.md — a named root, canonical, and what it does not decide
;;; ===========================================================================

;; workspace.md: "The path is resolved to a canonical form at registration" and "It supplies a
;; canonical path. It does not decide what is inside."
(check-that "a workspace path is canonical, and membership is not its decision"
  (if (need "eutopia-workspace" '(eutopia workspace)
           '(workspace-register workspace-lookup))
      (let* ((w (resolve-module '(eutopia workspace)))
             (state ((module-ref w 'make-workspace-state)))
             (register (module-ref w 'workspace-register))
             (lookup (module-ref w 'workspace-lookup)))
        (when (not (file-exists? "/tmp/es-ws")) (mkdir "/tmp/es-ws"))
        (when (not (file-exists? "/tmp/es-ws/sub")) (mkdir "/tmp/es-ws/sub"))
        (register state (field 'name 'proj) (field 'path "/tmp/es-ws/sub/../"))
        (let ((got (lookup state (field 'name 'proj))))
          (and ;; `..` is resolved at registration, not left for a later comparison.
           (equal? "/tmp/es-ws" (cadr (assoc 'path (cdr got))))
           ;; The component exports no membership predicate: that belongs to the sandbox
           ;; policy.
           (not (exports? '(eutopia workspace) 'workspace-contains?))
           (not (exports? '(eutopia workspace) 'workspace-inside?)))))
      #f))

;; workspace.md: "Can a session be bound to two workspaces: not at one time." and "A workspace
;; that no longer exists is reported when the session resumes."
(check-that "a session is bound to one workspace at a time"
  (if (need "eutopia-workspace" '(eutopia workspace)
           '(workspace-register workspace-bind workspace-of))
      (let* ((w (resolve-module '(eutopia workspace)))
             (state ((module-ref w 'make-workspace-state)))
             (register (module-ref w 'workspace-register))
             (bind (module-ref w 'workspace-bind))
             (of (module-ref w 'workspace-of)))
        (for-each (lambda (p) (when (not (file-exists? p)) (mkdir p)))
                  (list "/tmp/es-ws1" "/tmp/es-ws2"))
        (register state (field 'name 'w1) (field 'path "/tmp/es-ws1"))
        (register state (field 'name 'w2) (field 'path "/tmp/es-ws2"))
        (bind state (field 'name 'w1) (field 'session 's-1))
        (bind state (field 'name 'w2) (field 'session 's-1))
        (and ;; The second binding took effect; the session moved rather than being in two.
         (equal? 'w2 (cadr (assoc 'name (cdr (of state (field 'session 's-1))))))))
      #f))

;;; ---------------------------------------------------------------------------

;; workspace.md §Membership: "The binding is in the session record, not in this component's
;; memory. A resumed session returns to the directory it was working in." A session handed in
;; as a record answers from its own entries, so a fresh registry — a restart — still knows
;; which workspace it was bound to.
(check-that "a session's workspace binding is recorded in the session, and survives a new registry"
  (if (need "eutopia-workspace" '(eutopia workspace)
           '(workspace-register workspace-bind workspace-of))
      (let* ((w (resolve-module '(eutopia workspace)))
             (sess (resolve-module '(eutopia session)))
             (register (module-ref w 'workspace-register))
             (bind (module-ref w 'workspace-bind))
             (of (module-ref w 'workspace-of))
             (state1 ((module-ref w 'make-workspace-state)))
             (session (module-ref sess 'session-open)))
        (when (not (file-exists? "/tmp/es-ws-persist")) (mkdir "/tmp/es-ws-persist"))
        (let ((rec (session (field 'id "s-persist") (field 'producer 'user))))
          (register state1 (field 'name 'wpersist) (field 'path "/tmp/es-ws-persist"))
          (bind state1 (field 'name 'wpersist) (field 'session rec))
          ;; a second registry stands for a restart: the deployment registers its workspaces
          ;; again, and the record still says which one this session was bound to.
          (let* ((state2 ((module-ref w 'make-workspace-state)))
                 (_ (register state2 (field 'name 'wpersist) (field 'path "/tmp/es-ws-persist")))
                 (answer (of state2 (field 'session rec))))
            (and (equal? 'workspace (car answer))
                 (equal? 'wpersist (cadr (assoc 'name (cdr answer))))
                 (equal? "/tmp/es-ws-persist" (cadr (assoc 'path (cdr answer))))))))
      #f))

;;; ---------------------------------------------------------------------------
;;; The component contract, checked for every component this repository ships.
;;;
;;; assembly.md §What a component is: component-provides, component-version, and the effect
;;; body named after the component.
;;; ---------------------------------------------------------------------------

(define (component-export-list name)
  (let ((iface (resolve-interface name)) (out '()))
    (module-for-each (lambda (sym var) (set! out (cons sym out))) iface)
    out))

(define (component-local name)
  (let* ((parts (string-split (symbol->string name) #\-))
         (local (if (and (pair? parts) (string=? (car parts) "eutopia"))
                    (cdr parts) parts)))
    (string-join local "-")))

(define (component-body-name name)
  (string->symbol (string-append (component-local name) "-effect-body")))

(define (component-contract-holds? module)
  (let* ((iface (component-export-list module))
         (provides (let ((v (module-variable (resolve-interface module) 'component-provides)))
                     (and v (variable-bound? v) ((variable-ref v))))))
    (and (memq 'component-provides iface)
         (memq 'component-version iface)
         (and (list? provides) (pair? provides)
              (every (lambda (name) (if (memq (component-body-name name) iface) #t #f))
                     provides)))))

(check-that "every storage component exports the contract, body named after the component"
  (every (lambda (m) (component-contract-holds? m))
         '((eutopia storage) (eutopia spill) (eutopia attachment) (eutopia workspace))))

;; attachment.md §Chunked staging: an upload opens, its bytes arrive numbered (any order,
;; possibly repeated), a status answers what is there, a commit admits the assembled content.
(check-that "chunks may arrive out of order, a status says what is there, a commit admits it"
  (if (need "eutopia-attachment" '(eutopia attachment)
           '(upload-open upload-chunk upload-status upload-commit upload-abort))
      (let* ((a (resolve-module '(eutopia attachment)))
             (configure (module-ref a 'attachment-configure))
             (open (module-ref a 'upload-open))
             (chunk (module-ref a 'upload-chunk))
             (status (module-ref a 'upload-status))
             (commit (module-ref a 'upload-commit))
             (abort (module-ref a 'upload-abort))
             (read* (module-ref a 'attachment-read))
             (op (begin (configure (field 'root "/tmp/es-att-chunks"))
                        (open (field 'media-type 'text/plain) (field 'bytes 10))))
             (id (cadr (assoc 'upload-id op))))
        (chunk (field 'upload-id id) (field 'index 1) (field 'data "world"))
        (chunk (field 'upload-id id) (field 'index 0) (field 'data "hello"))
        ;; sending an index twice is not an error
        (chunk (field 'upload-id id) (field 'index 0) (field 'data "hello"))
        (let* ((st (status (field 'upload-id id)))
               (received (cdr (assoc 'received st)))
               (ref (commit (field 'upload-id id) (field 'media-type 'text/plain))))
          (and
           (equal? received '(0 1))
           (eq? (car ref) 'attachment-ref)
           (equal? "helloworld"
                   (read* (field 'id (cadr (assoc 'id (cdr ref))))))
           ;; abort is harmless on an upload already committed (its directory is gone)
           (abort (field 'upload-id id))
           #t)))
      #f))

;; A commit is held to the declaration made at open: the size must add up, and a declared
;; digest must match. A refusal drops the upload.
(check-that "a commit refuses a size or digest that contradicts what was declared"
  (if (need "eutopia-attachment" '(eutopia attachment)
           '(upload-open upload-chunk upload-commit))
      (let* ((a (resolve-module '(eutopia attachment)))
             (configure (module-ref a 'attachment-configure))
             (open (module-ref a 'upload-open))
             (chunk (module-ref a 'upload-chunk))
             (commit (module-ref a 'upload-commit))
             (status (module-ref a 'upload-status)))
        (configure (field 'root "/tmp/es-att-chunk-refuse"))
        (let* ((op (open (field 'media-type 'text/plain) (field 'bytes 10)))
               (id (cadr (assoc 'upload-id op))))
          (chunk (field 'upload-id id) (field 'index 0) (field 'data "hello"))
          ;; declared 10 bytes, sent 5
          (let ((r (commit (field 'upload-id id))))
            (and (equal? (list-head r 2) (list 'refused 'size-does-not-match))
                 ;; the upload is gone after the refusal
                 (not (status (field 'upload-id id))))))
        (let* ((op (open (field 'media-type 'text/plain) (field 'bytes 10)))
               (id (cadr (assoc 'upload-id op))))
          (chunk (field 'upload-id id) (field 'index 0) (field 'data "helloworld"))
          (let ((r (commit (field 'upload-id id) (field 'digest "not-the-digest"))))
            (and (equal? (car r) 'refused)
                 (equal? (cadr r) 'digest-does-not-match)))))
      #f))

(format #t "~%passed: ~a  failed: ~a~%" passed failed)
(exit (if (= failed 0) 0 1))
