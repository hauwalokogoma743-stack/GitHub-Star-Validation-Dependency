;; bot-star-detector.clar
;;
;; This contract models whether individual GitHub stargazers are likely
;; to be real humans or bots / alternate accounts.
;;
;; It stores a registry of stargazers keyed by an auto-incrementing id
;; and keeps simple aggregate counts for how many stargazers exist and
;; how many are currently flagged as bots.

;; -----------------------------
;; constants
;; -----------------------------

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-NOT-OWNER u100)

;; -----------------------------
;; data vars
;; -----------------------------

;; Next stargazer identifier to allocate.
(define-data-var next-id uint u1)

;; Total number of stargazers that have ever been registered.
(define-data-var total-stargazers uint u0)

;; Number of stargazers currently flagged as bots.
(define-data-var total-bots uint u0)

;; -----------------------------
;; data maps
;; -----------------------------

;; Each stargazer record tracks:
;; - owner:      the principal that registered this stargazer record
;; - username:   GitHub username or other stable identifier (as bytes)
;; - first-star-height: approximate block height of first star event
;; - suspicion-score:   simple signed score (-100..100) where higher is
;;                      more suspicious
;; - is-bot:    current classification flag for this stargazer
(define-map stargazers
  { id: uint }
  {
    owner: principal,
    username: (buff 64),
    first-star-height: uint,
    suspicion-score: int,
    is-bot: bool
  }
)

;; -----------------------------
;; private helpers
;; -----------------------------

;; Clamp a suspicion score into the inclusive range [-100, 100].
(define-private (normalize-score (score int))
  (let (
        (min-score -100)
        (max-score 100)
       )
    (if (> score max-score)
        max-score
        (if (< score min-score)
            min-score
            score))))

;; Internal helper to recompute the total-bots counter when a
;; stargazer's classification flag changes.
(define-private (update-bot-counter (was-bot bool) (is-bot bool))
  (let ((current (var-get total-bots)))
    (if (and (not was-bot) is-bot)
        ;; we just marked a new bot
        (var-set total-bots (+ current u1))
        (if (and was-bot (not is-bot))
            ;; we just unmarked a bot
            (var-set total-bots (if (> current u0)
                                     (- current u1)
                                     u0))
            ;; no change in classification
            (var-set total-bots current)))))

;; -----------------------------
;; public functions
;; -----------------------------

;; Register a new stargazer with an initial suspicion score.
;;
;; Returns the numeric identifier allocated to this stargazer.
(define-public (register-stargazer
    (username (buff 64))
    (first-star-height uint)
    (suspicion-score int))
  (let (
        (id (var-get next-id))
        (normalized (normalize-score suspicion-score))
       )
    (begin
      (map-set stargazers
        { id: id }
        {
          owner: tx-sender,
          username: username,
          first-star-height: first-star-height,
          suspicion-score: normalized,
          is-bot: false
        })
      (var-set next-id (+ id u1))
      (var-set total-stargazers (+ (var-get total-stargazers) u1))
      (ok id))))

;; Update the suspicion score for a stargazer that you own.
;;
;; Errors:
;; - ERR-NOT-FOUND if no such stargazer id exists.
;; - ERR-NOT-OWNER if the caller did not register this stargazer.
(define-public (update-suspicion
    (id uint)
    (new-score int))
  (let ((maybe (map-get? stargazers { id: id })))
    (match maybe
      record
        (if (is-eq (get owner record) tx-sender)
            (let ((normalized (normalize-score new-score)))
              (begin
                (map-set stargazers
                  { id: id }
                  {
                    owner: (get owner record),
                    username: (get username record),
                    first-star-height: (get first-star-height record),
                    suspicion-score: normalized,
                    is-bot: (get is-bot record)
                  })
                (ok true)))
            (err ERR-NOT-OWNER))
      (err ERR-NOT-FOUND))))

;; Mark or unmark a stargazer as a bot.
;;
;; This updates both the per-stargazer record and the aggregate
;; total-bots counter. Only the original owner can change the flag.
(define-public (set-bot-flag
    (id uint)
    (flag bool))
  (let ((maybe (map-get? stargazers { id: id })))
    (match maybe
      record
        (if (is-eq (get owner record) tx-sender)
            (let ((previous (get is-bot record)))
              (begin
                (map-set stargazers
                  { id: id }
                  {
                    owner: (get owner record),
                    username: (get username record),
                    first-star-height: (get first-star-height record),
                    suspicion-score: (get suspicion-score record),
                    is-bot: flag
                  })
                (update-bot-counter previous flag)
                (ok flag)))
            (err ERR-NOT-OWNER))
      (err ERR-NOT-FOUND))))

;; -----------------------------
;; read-only functions
;; -----------------------------

;; Look up a stargazer by id.
(define-read-only (get-stargazer (id uint))
  (map-get? stargazers { id: id }))

;; Return the total number of stargazers that have been registered.
(define-read-only (get-total-stargazers)
  (var-get total-stargazers))

;; Return how many registered stargazers are currently flagged as bots.
(define-read-only (get-total-bots)
  (var-get total-bots))

;; Convenience function that answers the simple question:
;; "is this stargazer currently flagged as a bot?"
(define-read-only (is-bot? (id uint))
  (let ((maybe (map-get? stargazers { id: id })))
    (match maybe
      record (some (get is-bot record))
      none)))
