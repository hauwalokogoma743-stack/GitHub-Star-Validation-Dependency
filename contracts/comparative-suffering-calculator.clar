;; comparative-suffering-calculator.clar
;;
;; This contract tracks star counts for multiple projects and computes
;; a simple "impostor index" that describes how far behind a project is
;; relative to its expectations and to the most-starred peer project.

;; -----------------------------
;; constants
;; -----------------------------

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-ALREADY-REGISTERED u101)

;; -----------------------------
;; data vars
;; -----------------------------

;; The highest observed star count across all projects.
(define-data-var top-star-count uint u0)

;; How many distinct projects have been registered.
(define-data-var project-count uint u0)

;; -----------------------------
;; data maps
;; -----------------------------

;; Each project is identified by an opaque byte identifier
;; (for example a GitHub repository full-name encoded as UTF-8 bytes).
;;
;; - owner:          the principal that registered this project
;; - current-stars:  last recorded GitHub star count
;; - expected-stars: optional count representing how many stars the
;;                   maintainer thinks the project "deserves"
(define-map projects
  { id: (buff 64) }
  {
    owner: principal,
    current-stars: uint,
    expected-stars: (optional uint)
  }
)

;; -----------------------------
;; private helpers
;; -----------------------------

;; Compute max(a - b, 0) for unsigned integers.
(define-private (uint-gap (a uint) (b uint))
  (if (> a b)
      (- a b)
      u0))

;; -----------------------------
;; public functions
;; -----------------------------

;; Register a new project.
;;
;; Fails with ERR-ALREADY-REGISTERED if the project identifier is
;; already present in the projects map.
(define-public (register-project
    (id (buff 64))
    (current-stars uint)
    (expected (optional uint)))
  (let ((existing (map-get? projects { id: id })))
    (match existing
      existing-project (err ERR-ALREADY-REGISTERED)
      (begin
        (map-set projects
          { id: id }
          {
            owner: tx-sender,
            current-stars: current-stars,
            expected-stars: expected
          })
        (var-set project-count (+ (var-get project-count) u1))
        (let ((current-top (var-get top-star-count)))
          (if (> current-stars current-top)
              (var-set top-star-count current-stars)
              (var-set top-star-count current-top)))
        (ok true)))))

;; Update the recorded star count for a project.
;;
;; Anyone may submit a new star count; the owner is not enforced here
;; so that off-chain indexers can freely update metrics.
(define-public (update-stars
    (id (buff 64))
    (new-stars uint))
  (let ((maybe (map-get? projects { id: id })))
    (match maybe
      project
        (begin
          (map-set projects
            { id: id }
            {
              owner: (get owner project),
              current-stars: new-stars,
              expected-stars: (get expected-stars project)
            })
          (let ((current-top (var-get top-star-count)))
            (if (> new-stars current-top)
                (var-set top-star-count new-stars)
                (var-set top-star-count current-top)))
          (ok true))
      (err ERR-NOT-FOUND))))

;; Update the expected star count for a project.
;;
;; Only the owner that originally registered the project may change its
;; expectation; this keeps the "impostor index" somewhat personal.
(define-public (update-expected-stars
    (id (buff 64))
    (expected (optional uint)))
  (let ((maybe (map-get? projects { id: id })))
    (match maybe
      project
        (if (is-eq (get owner project) tx-sender)
            (begin
              (map-set projects
                { id: id }
                {
                  owner: (get owner project),
                  current-stars: (get current-stars project),
                  expected-stars: expected
                })
              (ok true))
            (err ERR-ALREADY-REGISTERED))
      (err ERR-NOT-FOUND))))

;; -----------------------------
;; read-only functions
;; -----------------------------

;; Fetch a project record by identifier.
(define-read-only (get-project (id (buff 64)))
  (map-get? projects { id: id }))

;; Return the current number of registered projects.
(define-read-only (get-project-count)
  (var-get project-count))

;; Return the highest observed star count across all projects.
(define-read-only (get-top-star-count)
  (var-get top-star-count))

;; Compute the "impostor index" for a project as:
;;   gap-to-expected + gap-to-top
;; where
;;   gap-to-expected = max(expected-stars - current-stars, 0)
;;   gap-to-top      = max(top-star-count - current-stars, 0)
;;
;; The result is wrapped in an option; `none` is returned if the
;; project id is unknown.
(define-read-only (get-impostor-index (id (buff 64)))
  (let ((maybe (map-get? projects { id: id })))
    (match maybe
      project
        (let (
              (current (get current-stars project))
              (expected (default-to current (get expected-stars project)))
              (top (var-get top-star-count))
              (gap-expected (uint-gap expected current))
              (gap-top (uint-gap top current))
             )
          (some (+ gap-expected gap-top)))
      none)))
