;; Vacuum-Driven Architecture
;; Triggers deep cleaning when deadlines approach T-minus 2 hours
;;
;; This contract manages cleaning tasks with deadline-aware prioritization.
;; When work deadlines are near, cleaning tasks automatically escalate in priority,
;; ensuring that important chores interrupt productive work at the worst possible time.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-priority (err u102))
(define-constant err-invalid-deadline (err u103))
(define-constant err-task-completed (err u104))
(define-constant err-unauthorized (err u105))

;; Critical threshold: 120 minutes (2 hours)
(define-constant critical-threshold u120)

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var emergency-mode-active bool false)
(define-data-var total-tasks-completed uint u0)

;; Task status constants
(define-constant status-pending "pending")
(define-constant status-active "active")
(define-constant status-completed "completed")
(define-constant status-emergency "emergency")

;; Data Maps
(define-map tasks
  { task-id: uint }
  {
    creator: principal,
    description: (string-ascii 256),
    deadline: uint,
    priority: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    escalated: bool
  }
)

(define-map user-task-count
  { user: principal }
  { count: uint }
)

(define-map cleaning-sessions
  { session-id: uint }
  {
    start-time: uint,
    end-time: (optional uint),
    tasks-completed: uint,
    intensity: uint
  }
)

(define-map emergency-activations
  { activation-id: uint }
  {
    timestamp: uint,
    reason: (string-ascii 128),
    duration: uint
  }
)

;; Private Functions

(define-private (calculate-urgency (deadline uint) (current-time uint))
  (let
    (
      (time-remaining (if (> deadline current-time)
                          (- deadline current-time)
                          u0))
    )
    (if (<= time-remaining critical-threshold)
        u10  ;; Maximum urgency
        (if (<= time-remaining u240)  ;; 4 hours
            u7
            (if (<= time-remaining u480)  ;; 8 hours
                u5
                u3)))
  )
)

(define-private (should-escalate (deadline uint) (current-time uint))
  (<= (- deadline current-time) critical-threshold)
)

(define-private (increment-user-task-count (user principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? user-task-count { user: user })))
    )
    (map-set user-task-count
      { user: user }
      { count: (+ (get count current-count) u1) }
    )
  )
)

;; Read-only Functions

(define-read-only (get-task (task-id uint))
  (ok (map-get? tasks { task-id: task-id }))
)

(define-read-only (get-user-task-count (user principal))
  (ok (get count (default-to { count: u0 } (map-get? user-task-count { user: user }))))
)

(define-read-only (is-emergency-mode)
  (ok (var-get emergency-mode-active))
)

(define-read-only (get-total-completed)
  (ok (var-get total-tasks-completed))
)

(define-read-only (get-task-counter)
  (ok (var-get task-counter))
)

(define-read-only (calculate-current-urgency (task-id uint) (current-time uint))
  (match (map-get? tasks { task-id: task-id })
    task (ok (calculate-urgency (get deadline task) current-time))
    (err err-not-found)
  )
)

(define-read-only (get-cleaning-session (session-id uint))
  (ok (map-get? cleaning-sessions { session-id: session-id }))
)

(define-read-only (get-emergency-activation (activation-id uint))
  (ok (map-get? emergency-activations { activation-id: activation-id }))
)

;; Public Functions

(define-public (create-task (description (string-ascii 256)) (deadline uint) (priority uint))
  (let
    (
      (new-task-id (+ (var-get task-counter) u1))
      (current-time stacks-block-height)
    )
    (asserts! (<= priority u10) err-invalid-priority)
    (asserts! (> deadline current-time) err-invalid-deadline)
    
    (map-set tasks
      { task-id: new-task-id }
      {
        creator: tx-sender,
        description: description,
        deadline: deadline,
        priority: priority,
        status: status-pending,
        created-at: current-time,
        completed-at: none,
        escalated: false
      }
    )
    
    (var-set task-counter new-task-id)
    (increment-user-task-count tx-sender)
    
    (ok new-task-id)
  )
)

(define-public (activate-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get creator task) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status task) status-pending) err-task-completed)
    
    (let
      (
        (new-status (if (should-escalate (get deadline task) current-time)
                        status-emergency
                        status-active))
        (is-escalated (should-escalate (get deadline task) current-time))
      )
      (map-set tasks
        { task-id: task-id }
        (merge task {
          status: new-status,
          escalated: is-escalated
        })
      )
      
      (if is-escalated
          (var-set emergency-mode-active true)
          true
      )
      
      (ok is-escalated)
    )
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq (get creator task) tx-sender) err-unauthorized)
    (asserts! (not (is-eq (get status task) status-completed)) err-task-completed)
    
    (map-set tasks
      { task-id: task-id }
      (merge task {
        status: status-completed,
        completed-at: (some current-time)
      })
    )
    
    (var-set total-tasks-completed (+ (var-get total-tasks-completed) u1))
    
    (ok true)
  )
)

(define-public (start-cleaning-session (intensity uint))
  (let
    (
      (session-id (var-get task-counter))
      (current-time stacks-block-height)
    )
    (asserts! (<= intensity u10) err-invalid-priority)
    
    (map-set cleaning-sessions
      { session-id: session-id }
      {
        start-time: current-time,
        end-time: none,
        tasks-completed: u0,
        intensity: intensity
      }
    )
    
    (ok session-id)
  )
)

(define-public (end-cleaning-session (session-id uint) (tasks-completed uint))
  (let
    (
      (session (unwrap! (map-get? cleaning-sessions { session-id: session-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-none (get end-time session)) err-task-completed)
    
    (map-set cleaning-sessions
      { session-id: session-id }
      (merge session {
        end-time: (some current-time),
        tasks-completed: tasks-completed
      })
    )
    
    (ok true)
  )
)

(define-public (trigger-emergency-protocol (reason (string-ascii 128)) (duration uint))
  (let
    (
      (activation-id (var-get task-counter))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set emergency-activations
      { activation-id: activation-id }
      {
        timestamp: current-time,
        reason: reason,
        duration: duration
      }
    )
    
    (var-set emergency-mode-active true)
    
    (ok activation-id)
  )
)

(define-public (deactivate-emergency-mode)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set emergency-mode-active false)
    (ok true)
  )
)

;; title: vacuum-driven-architecture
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

