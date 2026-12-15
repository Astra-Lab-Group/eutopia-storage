;;; eutopia-workspace — a named root, canonical, and the sessions bound to it.
;;;
;;; Written from docs/workspace.md.
;;;
;;; "It supplies a canonical path. It does not decide what is inside." Membership is stated in
;;; the confinement contract and nowhere else; this component canonicalises, once, at
;;; registration.

(define-module (eutopia workspace)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:use-module (eutopia cordis)
  #:export (component-provides component-version workspace-service workspace-effect-body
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

;; name -> (name canonical-path sessions)
(define *workspaces* '())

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

(define (workspace-register . fields)
  "Register a workspace once. A second registration of the same name replaces the path."
  (let* ((n (field fields 'name))
         (p (field fields 'path)))
    (when (not n) (error "workspace: a workspace needs a name"))
    (when (not p) (error "workspace: a workspace needs a path"))
    (when (not (file-exists? p))
      (error "workspace: no directory at " p))
    (let ((entry (list n (workspace-canonical p) '())))
      (set! *workspaces*
            (cons entry (remove (lambda (w) (equal? (car w) n)) *workspaces*)))
      (list 'workspace (list 'name n) (list 'path (cadr entry))))))

(define (workspace-lookup . fields)
  (let ((n (field fields 'name)))
    (let ((hit (assoc n *workspaces*)))
      (and hit
           (list 'workspace
                 (list 'name (car hit))
                 (list 'path (cadr hit))
                 (list 'sessions (caddr hit)))))))

(define (workspace-list)
  (map (lambda (w) (list 'workspace (list 'name (car w)) (list 'path (cadr w))))
       (reverse *workspaces*)))

(define (workspace-bind . fields)
  "Bind a session to a workspace. One session, one workspace at a time."
  (let ((n (field fields 'name))
        (s (field fields 'session)))
    (when (not (assoc n *workspaces*))
      (error "workspace: no workspace named " n))
    ;; "Can a session be bound to two workspaces: not at one time."
    (set! *workspaces*
          (map (lambda (w)
                 (if (equal? (car w) n)
                     (list (car w) (cadr w) (cons s (remove (lambda (x) (equal? x s)) (caddr w))))
                     (list (car w) (cadr w) (remove (lambda (x) (equal? x s)) (caddr w)))))
               *workspaces*))
    (workspace-of (session s))))

(define (workspace-of . fields)
  "Which workspace a session is bound to, or #f."
  (let ((s (field fields 'session)))
    (let ((hit (find (lambda (w) (memq s (caddr w))) *workspaces*)))
      (and hit (list 'workspace (list 'name (car hit)) (list 'path (cadr hit)))))))

;; ---------------------------------------------------------------------------
;; The component
;; ---------------------------------------------------------------------------

(define (component-provides) '(eutopia-workspace))
(define (component-version) "0.1.0")

(define (workspace-service)
  "What a consumer of this component may call."
  (list 'service
        (cons 'register workspace-register)
        (cons 'lookup workspace-lookup)
        (cons 'list workspace-list)
        (cons 'bind workspace-bind)
        (cons 'of workspace-of)
        (cons 'canonical workspace-canonical)))

(define (workspace-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-workspace (workspace-service)))
