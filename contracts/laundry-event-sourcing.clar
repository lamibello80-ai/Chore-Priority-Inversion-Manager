;; Laundry Event Sourcing
;; Stores sock state transitions from 'pair' to 'legend'
;;
;; This contract implements an event sourcing pattern for tracking laundry items,
;; with a particular focus on the mysterious lifecycle of socks as they transition
;; from paired status to legendary lost status.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-state (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-invalid-event (err u205))

;; Sock state constants
(define-constant state-new "new")
(define-constant state-paired "paired")
(define-constant state-separated "separated")
(define-constant state-missing "missing")
(define-constant state-legend "legend")

;; Event type constants
(define-constant event-created "created")
(define-constant event-paired "paired")
(define-constant event-separated "separated")
(define-constant event-washed "washed")
(define-constant event-lost "lost")
(define-constant event-found "found")
(define-constant event-promoted "promoted")

;; Data Variables
(define-data-var event-counter uint u0)
(define-data-var sock-counter uint u0)
(define-data-var total-legends uint u0)
(define-data-var total-pairs uint u0)

;; Data Maps
(define-map socks
  { sock-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    color: (string-ascii 32),
    size: (string-ascii 16),
    state: (string-ascii 20),
    paired-with: (optional uint),
    created-at: uint,
    last-updated: uint,
    times-washed: uint,
    times-lost: uint
  }
)

(define-map events
  { event-id: uint }
  {
    sock-id: uint,
    event-type: (string-ascii 20),
    old-state: (string-ascii 20),
    new-state: (string-ascii 20),
    timestamp: uint,
    metadata: (string-ascii 128)
  }
)

(define-map sock-events-index
  { sock-id: uint, index: uint }
  { event-id: uint }
)

(define-map sock-event-count
  { sock-id: uint }
  { count: uint }
)

(define-map legendary-socks
  { legend-id: uint }
  {
    sock-id: uint,
    promoted-at: uint,
    story: (string-ascii 256)
  }
)

(define-map user-sock-count
  { user: principal }
  { count: uint }
)

(define-map pairs
  { pair-id: uint }
  {
    sock-one: uint,
    sock-two: uint,
    created-at: uint,
    broken-at: (optional uint),
    active: bool
  }
)

;; Private Functions

(define-private (record-event (sock-id uint) (event-type (string-ascii 20)) 
                             (old-state (string-ascii 20)) (new-state (string-ascii 20))
                             (metadata (string-ascii 128)))
  (let
    (
      (new-event-id (+ (var-get event-counter) u1))
      (event-count (default-to { count: u0 } (map-get? sock-event-count { sock-id: sock-id })))
      (new-count (+ (get count event-count) u1))
    )
    (map-set events
      { event-id: new-event-id }
      {
        sock-id: sock-id,
        event-type: event-type,
        old-state: old-state,
        new-state: new-state,
        timestamp: stacks-block-height,
        metadata: metadata
      }
    )
    
    (map-set sock-events-index
      { sock-id: sock-id, index: new-count }
      { event-id: new-event-id }
    )
    
    (map-set sock-event-count
      { sock-id: sock-id }
      { count: new-count }
    )
    
    (var-set event-counter new-event-id)
    new-event-id
  )
)

(define-private (increment-user-sock-count (user principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? user-sock-count { user: user })))
    )
    (map-set user-sock-count
      { user: user }
      { count: (+ (get count current-count) u1) }
    )
  )
)

;; Read-only Functions

(define-read-only (get-sock (sock-id uint))
  (ok (map-get? socks { sock-id: sock-id }))
)

(define-read-only (get-event (event-id uint))
  (ok (map-get? events { event-id: event-id }))
)

(define-read-only (get-sock-event-by-index (sock-id uint) (index uint))
  (match (map-get? sock-events-index { sock-id: sock-id, index: index })
    entry (ok (map-get? events { event-id: (get event-id entry) }))
    (err err-not-found)
  )
)

(define-read-only (get-sock-event-count (sock-id uint))
  (ok (get count (default-to { count: u0 } (map-get? sock-event-count { sock-id: sock-id }))))
)

(define-read-only (get-legendary-sock (legend-id uint))
  (ok (map-get? legendary-socks { legend-id: legend-id }))
)

(define-read-only (get-total-legends)
  (ok (var-get total-legends))
)

(define-read-only (get-total-pairs)
  (ok (var-get total-pairs))
)

(define-read-only (get-user-sock-count (user principal))
  (ok (get count (default-to { count: u0 } (map-get? user-sock-count { user: user }))))
)

(define-read-only (get-pair (pair-id uint))
  (ok (map-get? pairs { pair-id: pair-id }))
)

(define-read-only (get-counters)
  (ok {
    event-counter: (var-get event-counter),
    sock-counter: (var-get sock-counter),
    total-legends: (var-get total-legends),
    total-pairs: (var-get total-pairs)
  })
)

;; Public Functions

(define-public (create-sock (name (string-ascii 64)) (color (string-ascii 32)) (size (string-ascii 16)))
  (let
    (
      (new-sock-id (+ (var-get sock-counter) u1))
      (current-time stacks-block-height)
    )
    (map-set socks
      { sock-id: new-sock-id }
      {
        owner: tx-sender,
        name: name,
        color: color,
        size: size,
        state: state-new,
        paired-with: none,
        created-at: current-time,
        last-updated: current-time,
        times-washed: u0,
        times-lost: u0
      }
    )
    
    (record-event new-sock-id event-created "" state-new "Sock created")
    (var-set sock-counter new-sock-id)
    (increment-user-sock-count tx-sender)
    
    (ok new-sock-id)
  )
)

(define-public (pair-socks (sock-one-id uint) (sock-two-id uint))
  (let
    (
      (sock-one (unwrap! (map-get? socks { sock-id: sock-one-id }) err-not-found))
      (sock-two (unwrap! (map-get? socks { sock-id: sock-two-id }) err-not-found))
      (pair-id (+ (var-get total-pairs) u1))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get owner sock-one) tx-sender) err-unauthorized)
    (asserts! (is-eq (get owner sock-two) tx-sender) err-unauthorized)
    (asserts! (is-none (get paired-with sock-one)) err-invalid-state)
    (asserts! (is-none (get paired-with sock-two)) err-invalid-state)
    
    ;; Update sock-one
    (map-set socks
      { sock-id: sock-one-id }
      (merge sock-one {
        state: state-paired,
        paired-with: (some sock-two-id),
        last-updated: current-time
      })
    )
    
    ;; Update sock-two
    (map-set socks
      { sock-id: sock-two-id }
      (merge sock-two {
        state: state-paired,
        paired-with: (some sock-one-id),
        last-updated: current-time
      })
    )
    
    ;; Create pair record
    (map-set pairs
      { pair-id: pair-id }
      {
        sock-one: sock-one-id,
        sock-two: sock-two-id,
        created-at: current-time,
        broken-at: none,
        active: true
      }
    )
    
    (record-event sock-one-id event-paired (get state sock-one) state-paired "Paired with sock")
    (record-event sock-two-id event-paired (get state sock-two) state-paired "Paired with sock")
    (var-set total-pairs pair-id)
    
    (ok pair-id)
  )
)

(define-public (separate-socks (pair-id uint))
  (let
    (
      (pair (unwrap! (map-get? pairs { pair-id: pair-id }) err-not-found))
      (sock-one (unwrap! (map-get? socks { sock-id: (get sock-one pair) }) err-not-found))
      (sock-two (unwrap! (map-get? socks { sock-id: (get sock-two pair) }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (get active pair) err-invalid-state)
    (asserts! (is-eq (get owner sock-one) tx-sender) err-unauthorized)
    
    ;; Update sock-one
    (map-set socks
      { sock-id: (get sock-one pair) }
      (merge sock-one {
        state: state-separated,
        paired-with: none,
        last-updated: current-time
      })
    )
    
    ;; Update sock-two
    (map-set socks
      { sock-id: (get sock-two pair) }
      (merge sock-two {
        state: state-separated,
        paired-with: none,
        last-updated: current-time
      })
    )
    
    ;; Update pair
    (map-set pairs
      { pair-id: pair-id }
      (merge pair {
        broken-at: (some current-time),
        active: false
      })
    )
    
    (record-event (get sock-one pair) event-separated state-paired state-separated "Pair broken")
    (record-event (get sock-two pair) event-separated state-paired state-separated "Pair broken")
    
    (ok true)
  )
)

(define-public (report-lost (sock-id uint))
  (let
    (
      (sock (unwrap! (map-get? socks { sock-id: sock-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get owner sock) tx-sender) err-unauthorized)
    
    (map-set socks
      { sock-id: sock-id }
      (merge sock {
        state: state-missing,
        last-updated: current-time,
        times-lost: (+ (get times-lost sock) u1)
      })
    )
    
    (record-event sock-id event-lost (get state sock) state-missing "Sock reported missing")
    
    (ok true)
  )
)

(define-public (report-found (sock-id uint))
  (let
    (
      (sock (unwrap! (map-get? socks { sock-id: sock-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get owner sock) tx-sender) err-unauthorized)
    (asserts! (is-eq (get state sock) state-missing) err-invalid-state)
    
    (map-set socks
      { sock-id: sock-id }
      (merge sock {
        state: state-separated,
        last-updated: current-time
      })
    )
    
    (record-event sock-id event-found state-missing state-separated "Sock miraculously found")
    
    (ok true)
  )
)

(define-public (promote-to-legend (sock-id uint) (story (string-ascii 256)))
  (let
    (
      (sock (unwrap! (map-get? socks { sock-id: sock-id }) err-not-found))
      (legend-id (+ (var-get total-legends) u1))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get owner sock) tx-sender) err-unauthorized)
    (asserts! (>= (get times-lost sock) u3) err-invalid-state)
    
    (map-set socks
      { sock-id: sock-id }
      (merge sock {
        state: state-legend,
        last-updated: current-time
      })
    )
    
    (map-set legendary-socks
      { legend-id: legend-id }
      {
        sock-id: sock-id,
        promoted-at: current-time,
        story: story
      }
    )
    
    (record-event sock-id event-promoted (get state sock) state-legend "Ascended to legendary status")
    (var-set total-legends legend-id)
    
    (ok legend-id)
  )
)

(define-public (record-wash (sock-id uint))
  (let
    (
      (sock (unwrap! (map-get? socks { sock-id: sock-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get owner sock) tx-sender) err-unauthorized)
    
    (map-set socks
      { sock-id: sock-id }
      (merge sock {
        last-updated: current-time,
        times-washed: (+ (get times-washed sock) u1)
      })
    )
    
    (record-event sock-id event-washed (get state sock) (get state sock) "Sock washed")
    
    (ok true)
  )
)

;; title: laundry-event-sourcing
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

