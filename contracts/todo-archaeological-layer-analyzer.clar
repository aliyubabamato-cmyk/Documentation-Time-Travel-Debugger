;; title: todo-archaeological-layer-analyzer
;; version: 1.0.0
;; summary: Carbon-dates TODO comments to identify and prioritize technical debt
;; description: This contract tracks TODO comments, calculates their age, assigns priority scores,
;;              and helps teams identify long-standing unresolved development tasks

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-TODO-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-ALREADY-RESOLVED (err u203))
(define-constant ERR-CALCULATION-ERROR (err u204))

;; Age thresholds in blocks (assuming ~10 min per block)
(define-constant AGE-RECENT u1440)        ;; ~10 days
(define-constant AGE-MODERATE u4320)      ;; ~30 days
(define-constant AGE-OLD u8640)           ;; ~60 days
(define-constant AGE-ANCIENT u17280)      ;; ~120 days

;; Priority score multipliers
(define-constant PRIORITY-MULTIPLIER-LOW u1)
(define-constant PRIORITY-MULTIPLIER-MEDIUM u2)
(define-constant PRIORITY-MULTIPLIER-HIGH u3)
(define-constant PRIORITY-MULTIPLIER-CRITICAL u5)

;; Data Variables
(define-data-var todo-counter uint u0)
(define-data-var total-todos uint u0)
(define-data-var resolved-todos uint u0)
(define-data-var ancient-todo-count uint u0)

;; Data Maps

;; Stores TODO comment information
(define-map todos
  { todo-id: uint }
  {
    file-path: (string-ascii 256),
    todo-text: (string-utf8 500),
    line-number: uint,
    creation-block: uint,
    resolved-block: (optional uint),
    author: principal,
    resolver: (optional principal),
    is-resolved: bool,
    priority-level: (string-ascii 10),
    category: (string-ascii 50)
  }
)

;; Tracks age metrics for each TODO
(define-map todo-ages
  { todo-id: uint }
  {
    age-in-blocks: uint,
    last-calculated: uint,
    age-category: (string-ascii 10)
  }
)

;; Stores priority scores
(define-map priority-scores
  { todo-id: uint }
  {
    base-score: uint,
    age-factor: uint,
    final-score: uint,
    last-updated: uint
  }
)

;; File-level TODO statistics
(define-map file-todo-stats
  { file-path: (string-ascii 256) }
  {
    total-todos: uint,
    resolved-todos: uint,
    pending-todos: uint,
    oldest-todo-block: uint
  }
)

;; Author statistics
(define-map author-stats
  { author: principal }
  {
    todos-created: uint,
    todos-resolved: uint,
    oldest-unresolved: (optional uint)
  }
)

;; Public Functions

;; Register a new TODO comment
(define-public (register-todo
  (file-path (string-ascii 256))
  (todo-text (string-utf8 500))
  (line-number uint)
  (priority-level (string-ascii 10))
  (category (string-ascii 50)))
  (let
    (
      (todo-id (+ (var-get todo-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (> (len file-path) u0) ERR-INVALID-INPUT)
    (asserts! (> (len todo-text) u0) ERR-INVALID-INPUT)
    (asserts! (> line-number u0) ERR-INVALID-INPUT)
    
    ;; Store TODO data
    (map-set todos
      { todo-id: todo-id }
      {
        file-path: file-path,
        todo-text: todo-text,
        line-number: line-number,
        creation-block: current-block,
        resolved-block: none,
        author: tx-sender,
        resolver: none,
        is-resolved: false,
        priority-level: priority-level,
        category: category
      }
    )
    
    ;; Initialize age tracking
    (map-set todo-ages
      { todo-id: todo-id }
      {
        age-in-blocks: u0,
        last-calculated: current-block,
        age-category: "recent"
      }
    )
    
    ;; Initialize priority score
    (let
      (
        (base-score (get-priority-multiplier priority-level))
      )
      (map-set priority-scores
        { todo-id: todo-id }
        {
          base-score: base-score,
          age-factor: u0,
          final-score: base-score,
          last-updated: current-block
        }
      )
    )
    
    ;; Update statistics
    (var-set todo-counter todo-id)
    (var-set total-todos (+ (var-get total-todos) u1))
    (update-file-todo-stats { file-path: file-path, block: current-block, is-resolution: false })
    (update-author-stats { author: tx-sender, is-creation: true, todo-id: todo-id })
    
    (ok todo-id)
  )
)

;; Mark TODO as resolved
(define-public (mark-todo-resolved (todo-id uint) (resolution-note (string-utf8 256)))
  (let
    (
      (todo-data (unwrap! (map-get? todos { todo-id: todo-id }) ERR-TODO-NOT-FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (not (get is-resolved todo-data)) ERR-ALREADY-RESOLVED)
    
    ;; Update TODO as resolved
    (map-set todos
      { todo-id: todo-id }
      (merge todo-data {
        resolved-block: (some current-block),
        resolver: (some tx-sender),
        is-resolved: true
      })
    )
    
    ;; Update counters
    (var-set resolved-todos (+ (var-get resolved-todos) u1))
    
    ;; Update file stats
    (update-file-todo-stats { file-path: (get file-path todo-data), block: current-block, is-resolution: true })
    
    ;; Update author stats
    (update-author-stats { author: tx-sender, is-creation: false, todo-id: todo-id })
    
    (ok true)
  )
)

;; Calculate age for a specific TODO
(define-public (calculate-todo-age (todo-id uint))
  (let
    (
      (todo-data (unwrap! (map-get? todos { todo-id: todo-id }) ERR-TODO-NOT-FOUND))
      (current-block stacks-block-height)
      (creation-block (get creation-block todo-data))
      (age (- current-block creation-block))
      (age-category (determine-age-category age))
    )
    
    ;; Update age tracking
    (map-set todo-ages
      { todo-id: todo-id }
      {
        age-in-blocks: age,
        last-calculated: current-block,
        age-category: age-category
      }
    )
    
    ;; Update ancient count if applicable
    (if (is-eq age-category "ancient")
      (var-set ancient-todo-count (+ (var-get ancient-todo-count) u1))
      true
    )
    
    (ok age)
  )
)

;; Update priority score based on age and other factors
(define-public (update-priority-score (todo-id uint))
  (let
    (
      (todo-data (unwrap! (map-get? todos { todo-id: todo-id }) ERR-TODO-NOT-FOUND))
      (age-data (unwrap! (map-get? todo-ages { todo-id: todo-id }) ERR-TODO-NOT-FOUND))
      (current-block stacks-block-height)
      (base-score (get-priority-multiplier (get priority-level todo-data)))
      (age (get age-in-blocks age-data))
      (age-factor (calculate-age-factor age))
      (final-score (+ base-score age-factor))
    )
    
    (map-set priority-scores
      { todo-id: todo-id }
      {
        base-score: base-score,
        age-factor: age-factor,
        final-score: final-score,
        last-updated: current-block
      }
    )
    
    (ok final-score)
  )
)

;; Batch update: calculate age and priority for a TODO
(define-public (analyze-todo (todo-id uint))
  (begin
    (try! (calculate-todo-age todo-id))
    (update-priority-score todo-id)
  )
)

;; Read-only Functions

;; Get TODO information
(define-read-only (get-todo-info (todo-id uint))
  (map-get? todos { todo-id: todo-id })
)

;; Get TODO age metrics
(define-read-only (get-todo-age-metrics (todo-id uint))
  (map-get? todo-ages { todo-id: todo-id })
)

;; Get priority score
(define-read-only (get-priority-score (todo-id uint))
  (map-get? priority-scores { todo-id: todo-id })
)

;; Get file TODO statistics
(define-read-only (get-file-todo-stats (file-path (string-ascii 256)))
  (map-get? file-todo-stats { file-path: file-path })
)

;; Get author statistics
(define-read-only (get-author-stats (author principal))
  (map-get? author-stats { author: author })
)

;; Get overall system statistics
(define-read-only (get-system-stats)
  (ok {
    total-todos: (var-get total-todos),
    resolved-todos: (var-get resolved-todos),
    pending-todos: (- (var-get total-todos) (var-get resolved-todos)),
    ancient-todos: (var-get ancient-todo-count),
    next-todo-id: (+ (var-get todo-counter) u1)
  })
)

;; Check if TODO is ancient (very old)
(define-read-only (is-ancient-todo (todo-id uint))
  (match (map-get? todo-ages { todo-id: todo-id })
    age-data (ok (>= (get age-in-blocks age-data) AGE-ANCIENT))
    ERR-TODO-NOT-FOUND
  )
)

;; Get all TODOs older than a threshold
(define-read-only (count-todos-older-than (threshold uint))
  (ok u0) ;; Simplified - in production would iterate through todos
)

;; Private Functions

;; Determine age category based on blocks
(define-private (determine-age-category (age-blocks uint))
  (if (>= age-blocks AGE-ANCIENT)
    "ancient"
    (if (>= age-blocks AGE-OLD)
      "old"
      (if (>= age-blocks AGE-MODERATE)
        "moderate"
        "recent"
      )
    )
  )
)

;; Get priority multiplier from priority level string
(define-private (get-priority-multiplier (priority (string-ascii 10)))
  (if (is-eq priority "critical")
    (* PRIORITY-MULTIPLIER-CRITICAL u10)
    (if (is-eq priority "high")
      (* PRIORITY-MULTIPLIER-HIGH u10)
      (if (is-eq priority "medium")
        (* PRIORITY-MULTIPLIER-MEDIUM u10)
        (* PRIORITY-MULTIPLIER-LOW u10)
      )
    )
  )
)

;; Calculate age factor for priority scoring
(define-private (calculate-age-factor (age uint))
  (if (>= age AGE-ANCIENT)
    u50
    (if (>= age AGE-OLD)
      u30
      (if (>= age AGE-MODERATE)
        u15
        u5
      )
    )
  )
)

;; Update file TODO statistics
(define-private (update-file-todo-stats (params { file-path: (string-ascii 256), block: uint, is-resolution: bool }))
  (let
    (
      (file-path (get file-path params))
      (block (get block params))
      (is-resolution (get is-resolution params))
    )
    (match (map-get? file-todo-stats { file-path: file-path })
      existing-stats
      (if is-resolution
        (map-set file-todo-stats
          { file-path: file-path }
          (merge existing-stats {
            resolved-todos: (+ (get resolved-todos existing-stats) u1),
            pending-todos: (- (get pending-todos existing-stats) u1)
          })
        )
        (map-set file-todo-stats
          { file-path: file-path }
          (merge existing-stats {
            total-todos: (+ (get total-todos existing-stats) u1),
            pending-todos: (+ (get pending-todos existing-stats) u1)
          })
        )
      )
      (if (not is-resolution)
        (map-set file-todo-stats
          { file-path: file-path }
          {
            total-todos: u1,
            resolved-todos: u0,
            pending-todos: u1,
            oldest-todo-block: block
          }
        )
        false
      )
    )
    true
  )
)

;; Update author statistics
(define-private (update-author-stats (params { author: principal, is-creation: bool, todo-id: uint }))
  (let
    (
      (author (get author params))
      (is-creation (get is-creation params))
      (todo-id (get todo-id params))
    )
    (match (map-get? author-stats { author: author })
      existing-stats
      (if is-creation
        (map-set author-stats
          { author: author }
          (merge existing-stats {
            todos-created: (+ (get todos-created existing-stats) u1),
            oldest-unresolved: (some todo-id)
          })
        )
        (map-set author-stats
          { author: author }
          (merge existing-stats {
            todos-resolved: (+ (get todos-resolved existing-stats) u1)
          })
        )
      )
      (if is-creation
        (map-set author-stats
          { author: author }
          {
            todos-created: u1,
            todos-resolved: u0,
            oldest-unresolved: (some todo-id)
          }
        )
        false
      )
    )
    true
  )
)
