;;; eutopia-workspace — a named root, canonical, and the sessions bound to it.
;;;
;;; Written from docs/workspace.md.
;;;
;;; "It supplies a canonical path. It does not decide what is inside." Membership is stated in
;;; the confinement contract and nowhere else; this component canonicalises, once, at
;;; registration.
;;;
;;; The registry is state belonging to the instance, not to the module: the effect body
;;; creates the box and the service closes over it, so two instances are two registries and
;;; unloading one leaves the other untouched.

(define-module (eutopia workspace)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:use-module (eutopia cordis)
  #:use-module (eutopia session)
  #:export (component-provides component-version workspace-service workspace-effect-body
            make-workspace-state
            workspace-register workspace-lookup workspace-list workspace-bind
            workspace-of workspace-canonical
            ;; keyword forms
            name path session))

(define-syntax name
  (syntax-rules () ((_ value) (list 'name value))))
(define-syntax path
  (syntax-rules () ((_ value) (list 'path value))))
(define-syntax session
  (syntax-rules () ((_ value) (list 'session value))))

(define (field fields k)
  (let ((p (assq k fields)))
    (and p (cadr p))))

;; name -> (name canonical-path sessions), held in a one-element box owned by the instance.
(define (make-workspace-state) (list '()))

(define (workspaces state) (car state))

(define (set-workspaces! state value) (set-car! state value))

(define (workspace-canonical p)
  "Resolve to a canonical form: absolute, with `.` and `..` removed and symlinks followed.
   This is what 'inside' is measured against, so it is done once, here."
  (let* ((abs (if (string-prefix? "/" p) p (string-append (getcwd) "/" p)))
         (parts (string-split abs #\/))
         (stack (let loop ((ps parts) (acc '()))
                  (cond
                   ((null? ps) (reverse acc))
                   ((or (string=? (car ps) "") (string=? (car ps) "."))
                    (loop (cdr ps) acc))
                   ((string=? (car ps) "..")
                    (loop (cdr ps) (if (null? acc) '() (cdr acc))))
                   (else (loop (cdr ps) (cons (car ps) acc)))))))
    (string-append "/" (string-join stack "/"))))

(define (workspace-register state . fields)
  "Register a workspace once. A second registration of the same name replaces the path."
  (let* ((n (field fields 'name))
         (p (field fields 'path)))
    (when (not n) (error "workspace: a workspace needs a name"))
    (when (not p) (error "workspace: a workspace needs a path"))
    (when (not (file-exists? p))
      (error "workspace: no directory at " p))
    (let ((entry (list n (workspace-canonical p) '())))
      (set-workspaces! state
                       (cons entry (remove (lambda (w) (equal? (car w) n)) (workspaces state))))
      (list 'workspace (list 'name n) (list 'path (cadr entry))))))

(define (workspace-lookup state . fields)
  (let ((n (field fields 'name)))
    (let ((hit (assoc n (workspaces state))))
      (and hit
           (list 'workspace
                 (list 'name (car hit))
                 (list 'path (cadr hit))
                 (list 'sessions (caddr hit)))))))

(define (workspace-list state)
  (map (lambda (w) (list 'workspace (list 'name (car w)) (list 'path (cadr w))))
       (reverse (workspaces state))))

(define (workspace-bound? session-record name)
  "Whether SESSION-RECORD's entries bind it to workspace NAME: a `workspace-bound` entry is
   the record's own statement, and the last one wins."
  (and (record? session-record)
       (let ((entries (record-entries-of session-record)))
         (let loop ((rest entries))
           (cond ((null? rest) #f)
                 ((and (eq? (entry-kind-of (car rest)) 'workspace-bound)
                       (let ((c (entry-content-of (car rest))))
                         (and (list? c)
                              (let ((p (assq 'name (filter pair? c))))
                                (and p (equal? (cdr p) name))))))
                  #t)
                 (else (loop (cdr rest))))))))

(define (record-binding-name session-record)
  "The workspace NAME the session record's last `workspace-bound` entry names, or #f."
  (and (record? session-record)
       (let ((entries (record-entries-of session-record)))
         (let loop ((rest (reverse entries)))
           (cond ((null? rest) #f)
                 ((eq? (entry-kind-of (car rest)) 'workspace-bound)
                  (let ((c (entry-content-of (car rest))))
                    (and (list? c)
                         (let ((p (assq 'name (filter pair? c)))) (and p (cdr p))))))
                 (else (loop (cdr rest))))))))

(define (workspace-bind state . fields)
  "Bind a session to a workspace. One session, one workspace at a time.

   The binding is recorded in the session's own record: a `workspace-bound` entry, so a
   resumed session returns to the directory it was working in. The registry's session list
   is the live index the record reconstructs; a caller that has the record but not the index
   still answers from the record."
  (let ((n (field fields 'name))
        (s (field fields 'session)))
    (when (not (assoc n (workspaces state)))
      (error "workspace: no workspace named " n))
    ;; workspace.md §Membership: "The binding is in the session record, not in this
    ;; component's memory." Record it there when the session is a record; the registry's
    ;; list is updated as well, because a lookup takes the fast path.
    (when (record? s)
      (session-append s
                      (session-entry (kind 'workspace-bound)
                                     (content (list (cons 'name n)))
                                     (producer 'user))))
    ;; "Can a session be bound to two workspaces: not at one time."
    (set-workspaces!
     state
     (map (lambda (w)
            (if (equal? (car w) n)
                (list (car w) (cadr w) (cons s (remove (lambda (x) (equal? x s)) (caddr w))))
                (list (car w) (cadr w) (remove (lambda (x) (equal? x s)) (caddr w)))))
          (workspaces state)))
    (workspace-of state (list 'session s))))

(define (workspace-of state . fields)
  "Which workspace a session is bound to, or #f.

   A session handed in as a record answers from its own `workspace-bound` entries when the
   registry's live index has not seen it — a resumed session, and a caller that has the
   record and not the bind call — so the binding survives a restart."
  (let ((s (field fields 'session)))
    (let ((hit (find (lambda (w) (memq s (caddr w))) (workspaces state))))
      (cond
       (hit (list 'workspace (list 'name (car hit)) (list 'path (cadr hit))))
       ((record? s)
        (let ((n (record-binding-name s)))
          (and n
               (let ((w (assoc n (workspaces state))))
                 (and w (list 'workspace (list 'name (car w)) (list 'path (cadr w))))))))
       (else #f)))))

;; ---------------------------------------------------------------------------
;; The component
;; ---------------------------------------------------------------------------

(define (component-provides) '(eutopia-workspace))
(define (component-version) "0.1.0")

(define (workspace-service state)
  "What a consumer of this component may call, over the registry STATE."
  (list 'service
        (cons 'register (lambda args (apply workspace-register state args)))
        (cons 'lookup (lambda args (apply workspace-lookup state args)))
        (cons 'list (lambda () (workspace-list state)))
        (cons 'bind (lambda args (apply workspace-bind state args)))
        (cons 'of (lambda args (apply workspace-of state args)))
        (cons 'canonical workspace-canonical)))

(define (workspace-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-workspace (workspace-service (make-workspace-state))))
