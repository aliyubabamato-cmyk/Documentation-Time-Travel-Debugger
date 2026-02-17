;; title: comment-code-divergence-meter
;; version: 1.0.0
;; summary: Measures the divergence between code comments and actual implementation
;; description: This contract tracks code comments, implementation versions, and calculates
;;              divergence scores to identify when documentation becomes outdated

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-COMMENT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-CALCULATION-ERROR (err u104))

;; Divergence severity levels
(define-constant DIVERGENCE-LOW u25)
(define-constant DIVERGENCE-MEDIUM u50)
(define-constant DIVERGENCE-HIGH u75)

;; Data Variables
(define-data-var comment-counter uint u0)
(define-data-var total-divergence-score uint u0)
(define-data-var last-analysis-block uint u0)

;; Data Maps

;; Stores information about code comments
(define-map comments
  { comment-id: uint }
  {
    file-path: (string-ascii 256),
    comment-text: (string-utf8 500),
    line-number: uint,
    creation-block: uint,
    last-updated-block: uint,
    code-version: uint,
    author: principal,
    is-outdated: bool
  }
)

;; Tracks code implementation versions
(define-map code-versions
  { file-path: (string-ascii 256), version: uint }
  {
    update-block: uint,
    updated-by: principal,
    change-description: (string-utf8 256)
  }
)

;; Stores divergence metrics for each comment
(define-map divergence-scores
  { comment-id: uint }
  {
    score: uint,
    last-calculated-block: uint,
    blocks-since-update: uint,
    severity: (string-ascii 10)
  }
)

;; Tracks file-level statistics
(define-map file-stats
  { file-path: (string-ascii 256) }
  {
    total-comments: uint,
    outdated-comments: uint,
    current-version: uint,
    last-version-update: uint
  }
)

;; Public Functions

;; Register a new code comment
(define-public (register-comment 
  (file-path (string-ascii 256))
  (comment-text (string-utf8 500))
  (line-number uint)
  (code-version uint))
  (let
    (
      (comment-id (+ (var-get comment-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (> (len file-path) u0) ERR-INVALID-INPUT)
    (asserts! (> (len comment-text) u0) ERR-INVALID-INPUT)
    (asserts! (> line-number u0) ERR-INVALID-INPUT)
    
    ;; Store comment data
    (map-set comments
      { comment-id: comment-id }
      {
        file-path: file-path,
        comment-text: comment-text,
        line-number: line-number,
        creation-block: current-block,
        last-updated-block: current-block,
        code-version: code-version,
        author: tx-sender,
        is-outdated: false
      }
    )
    
    ;; Initialize divergence score
    (map-set divergence-scores
      { comment-id: comment-id }
      {
        score: u0,
        last-calculated-block: current-block,
        blocks-since-update: u0,
        severity: "none"
      }
    )
    
    ;; Update file statistics
    (update-file-stats { file-path: file-path, version: code-version })
    
    ;; Increment counter
    (var-set comment-counter comment-id)
    
    (ok comment-id)
  )
)

;; Update code version when implementation changes
(define-public (update-code-version
  (file-path (string-ascii 256))
  (new-version uint)
  (change-description (string-utf8 256)))
  (let
    (
      (current-block stacks-block-height)
    )
    (asserts! (> (len file-path) u0) ERR-INVALID-INPUT)
    (asserts! (> new-version u0) ERR-INVALID-INPUT)
    
    ;; Store version information
    (map-set code-versions
      { file-path: file-path, version: new-version }
      {
        update-block: current-block,
        updated-by: tx-sender,
        change-description: change-description
      }
    )
    
    ;; Update file stats with new version
    (match (map-get? file-stats { file-path: file-path })
      stats
      (map-set file-stats
        { file-path: file-path }
        (merge stats { 
          current-version: new-version,
          last-version-update: current-block
        })
      )
      false
    )
    
    ;; Mark potentially outdated comments
    (ok true)
  )
)

;; Calculate divergence score for a specific comment
(define-public (calculate-divergence (comment-id uint))
  (let
    (
      (comment-data (unwrap! (map-get? comments { comment-id: comment-id }) ERR-COMMENT-NOT-FOUND))
      (current-block stacks-block-height)
      (blocks-since-update (- current-block (get last-updated-block comment-data)))
      (file-path (get file-path comment-data))
      (comment-version (get code-version comment-data))
      (file-data (default-to 
        { total-comments: u0, outdated-comments: u0, current-version: u1, last-version-update: u0 }
        (map-get? file-stats { file-path: file-path })
      ))
      (current-version (get current-version file-data))
      (version-diff (if (>= current-version comment-version) (- current-version comment-version) u0))
      ;; Calculate score based on time and version differences
      (time-factor (/ blocks-since-update u10))
      (version-factor (* version-diff u20))
      (divergence-score (+ time-factor version-factor))
      (is-outdated (>= divergence-score DIVERGENCE-LOW))
      (severity (get-severity divergence-score))
    )
    
    ;; Update divergence score
    (map-set divergence-scores
      { comment-id: comment-id }
      {
        score: divergence-score,
        last-calculated-block: current-block,
        blocks-since-update: blocks-since-update,
        severity: severity
      }
    )
    
    ;; Update comment outdated status
    (map-set comments
      { comment-id: comment-id }
      (merge comment-data { is-outdated: is-outdated })
    )
    
    ;; Update total divergence
    (var-set total-divergence-score (+ (var-get total-divergence-score) divergence-score))
    (var-set last-analysis-block current-block)
    
    (ok divergence-score)
  )
)

;; Update comment when it's reviewed/modified
(define-public (update-comment
  (comment-id uint)
  (new-comment-text (string-utf8 500)))
  (let
    (
      (comment-data (unwrap! (map-get? comments { comment-id: comment-id }) ERR-COMMENT-NOT-FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get author comment-data)) ERR-NOT-AUTHORIZED)
    
    (map-set comments
      { comment-id: comment-id }
      (merge comment-data {
        comment-text: new-comment-text,
        last-updated-block: current-block,
        is-outdated: false
      })
    )
    
    ;; Reset divergence score
    (map-set divergence-scores
      { comment-id: comment-id }
      {
        score: u0,
        last-calculated-block: current-block,
        blocks-since-update: u0,
        severity: "none"
      }
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get comment information
(define-read-only (get-comment-info (comment-id uint))
  (map-get? comments { comment-id: comment-id })
)

;; Get divergence metrics for a comment
(define-read-only (get-divergence-metrics (comment-id uint))
  (map-get? divergence-scores { comment-id: comment-id })
)

;; Get code version information
(define-read-only (get-version-info (file-path (string-ascii 256)) (version uint))
  (map-get? code-versions { file-path: file-path, version: version })
)

;; Get file statistics
(define-read-only (get-file-stats (file-path (string-ascii 256)))
  (map-get? file-stats { file-path: file-path })
)

;; Get overall system statistics
(define-read-only (get-system-stats)
  (ok {
    total-comments: (var-get comment-counter),
    total-divergence: (var-get total-divergence-score),
    last-analysis: (var-get last-analysis-block)
  })
)

;; Check if comment is outdated
(define-read-only (is-comment-outdated (comment-id uint))
  (match (map-get? comments { comment-id: comment-id })
    comment (ok (get is-outdated comment))
    ERR-COMMENT-NOT-FOUND
  )
)

;; Private Functions

;; Update file statistics helper
(define-private (update-file-stats (params { file-path: (string-ascii 256), version: uint }))
  (let
    (
      (file-path (get file-path params))
      (version (get version params))
    )
    (match (map-get? file-stats { file-path: file-path })
      existing-stats
      (map-set file-stats
        { file-path: file-path }
        (merge existing-stats {
          total-comments: (+ (get total-comments existing-stats) u1)
        })
      )
      (map-set file-stats
        { file-path: file-path }
        {
          total-comments: u1,
          outdated-comments: u0,
          current-version: version,
          last-version-update: u0
        }
      )
    )
    true
  )
)

;; Determine severity level based on divergence score
(define-private (get-severity (score uint))
  (if (>= score DIVERGENCE-HIGH)
    "high"
    (if (>= score DIVERGENCE-MEDIUM)
      "medium"
      (if (>= score DIVERGENCE-LOW)
        "low"
        "none"
      )
    )
  )
)
