;; QuantumLibrary
;; A decentralized book publishing platform with chapter-based releases and reader consensus

;; Constants
(define-constant PUBLISHING_DIRECTOR tx-sender)
(define-constant MIN_READER_ADVANCE u500)
(define-constant SUBMISSION_WINDOW u1440) ;; ~15 days in blocks
(define-constant READER_THRESHOLD u750) ;; 75.0% represented as 750/1000
(define-constant MAX_PUBLISHING_ADVANCE u1200000000)
(define-constant MIN_PREMISE_LENGTH u15)
(define-constant MIN_OUTLINE_LENGTH u40)

;; Error codes
(define-constant ERR_DIRECTOR_ONLY (err u1000))
(define-constant ERR_INVALID_MANUSCRIPT (err u1001))
(define-constant ERR_DUPLICATE_ADVANCE (err u1002))
(define-constant ERR_INSUFFICIENT_ADVANCE (err u1003))
(define-constant ERR_SUBMISSION_EXPIRED (err u1004))
(define-constant ERR_CHAPTER_INVALID (err u1005))
(define-constant ERR_MANUSCRIPT_NOT_ACCEPTED (err u1006))
(define-constant ERR_INVALID_ADVANCE (err u1007))
(define-constant ERR_INVALID_CHAPTER_COUNT (err u1008))
(define-constant ERR_INVALID_PREMISE (err u1009))
(define-constant ERR_INVALID_OUTLINE (err u1010))

;; Data Maps and Variables
(define-map BookManuscripts
    { manuscript-id: uint }
    {
        author: principal,
        premise-hook: (string-ascii 100),
        outline-summary: (string-ascii 500),
        total-advance: uint,
        chapter-count: uint,
        current-chapter: uint,
        submission-burn-block: uint,
        submission-deadline: uint,
        status: (string-ascii 20),
        total-advocates: uint,
        total-critics: uint,
        total-reader-influence: uint
    }
)

(define-map ManuscriptChapters
    { manuscript-id: uint, chapter-id: uint }
    {
        chapter-advance: uint,
        chapter-draft: (string-ascii 200),
        status: (string-ascii 20),
        published-link: (optional (string-ascii 200))
    }
)

(define-map ReaderAdvances
    { manuscript-id: uint, reader: principal }
    {
        advance-amount: uint,
        backs-manuscript: bool,
        preordered-amount: uint
    }
)

(define-map ReaderLibraries
    { reader: principal }
    { total-preordered: uint }
)

(define-data-var manuscript-counter uint u0)

;; Helper function to get current burn block height
(define-private (current-block)
    burn-block-height
)

;; Private functions
(define-private (is-publishing-director)
    (is-eq tx-sender PUBLISHING_DIRECTOR)
)

(define-private (voting-power-from-advance (advance-amount uint))
    advance-amount
)

(define-private (is-valid-manuscript-id (manuscript-id uint))
    (and (> manuscript-id u0) (<= manuscript-id (var-get manuscript-counter)))
)

(define-private (is-valid-chapter-id (chapter-id uint) (chapter-count uint))
    (< chapter-id chapter-count)
)

(define-private (is-valid-advance (amount uint))
    (and (> amount u0) (<= amount MAX_PUBLISHING_ADVANCE))
)

(define-private (valid-premise (premise (string-ascii 100)))
    (>= (len premise) MIN_PREMISE_LENGTH)
)

(define-private (valid-outline (outline (string-ascii 500)))
    (>= (len outline) MIN_OUTLINE_LENGTH)
)

(define-private (validate-backing (backs bool))
    (if backs true false)
)

(define-private (accumulate-readers (backs bool) (power uint) (manuscript-snapshot (tuple (total-advocates uint) (total-critics uint) (total-reader-influence uint))))
    (let (
        (safe-backing (validate-backing backs))
        (advocates (get total-advocates manuscript-snapshot))
        (critics (get total-critics manuscript-snapshot))
        (total-power (get total-reader-influence manuscript-snapshot))
    )
        {
            total-advocates: (if safe-backing (+ advocates power) advocates),
            total-critics: (if safe-backing critics (+ critics power)),
            total-reader-influence: (+ total-power power)
        }
    )
)

(define-private (merge-manuscript-tallies (manuscript {
        author: principal,
        premise-hook: (string-ascii 100),
        outline-summary: (string-ascii 500),
        total-advance: uint,
        chapter-count: uint,
        current-chapter: uint,
        submission-burn-block: uint,
        submission-deadline: uint,
        status: (string-ascii 20),
        total-advocates: uint,
        total-critics: uint,
        total-reader-influence: uint
    })
    (updates {
        total-advocates: uint,
        total-critics: uint,
        total-reader-influence: uint
    }))
    (merge manuscript
        {
            total-advocates: (get total-advocates updates),
            total-critics: (get total-critics updates),
            total-reader-influence: (get total-reader-influence updates)
        }
    )
)

;; Public entrypoints

(define-public (submit-manuscript (premise-hook (string-ascii 100))
                                  (outline-summary (string-ascii 500))
                                  (total-advance uint)
                                  (chapter-count uint))
    (begin
        (asserts! (valid-premise premise-hook) ERR_INVALID_PREMISE)
        (asserts! (valid-outline outline-summary) ERR_INVALID_OUTLINE)
        (asserts! (is-valid-advance total-advance) ERR_INVALID_ADVANCE)
        (asserts! (and (> chapter-count u0) (<= chapter-count u8)) ERR_INVALID_CHAPTER_COUNT)

        (let (
              (new-id (+ (var-get manuscript-counter) u1))
              (current-height (current-block))
        )
            (map-set BookManuscripts
                { manuscript-id: new-id }
                {
                    author: tx-sender,
                    premise-hook: premise-hook,
                    outline-summary: outline-summary,
                    total-advance: total-advance,
                    chapter-count: chapter-count,
                    current-chapter: u0,
                    submission-burn-block: current-height,
                    submission-deadline: (+ current-height SUBMISSION_WINDOW),
                    status: "QUERY_PHASE",
                    total-advocates: u0,
                    total-critics: u0,
                    total-reader-influence: u0
                }
            )
            (var-set manuscript-counter new-id)
            (ok new-id)
        )
    )
)

(define-public (write-chapter (manuscript-id uint)
                              (chapter-id uint)
                              (chapter-advance uint)
                              (chapter-draft (string-ascii 200)))
    (begin
        (asserts! (>= (len chapter-draft) MIN_OUTLINE_LENGTH) ERR_INVALID_OUTLINE)
        (let ((manuscript (unwrap! (map-get? BookManuscripts {manuscript-id: manuscript-id}) ERR_INVALID_MANUSCRIPT)))
            (asserts! (is-valid-manuscript-id manuscript-id) ERR_INVALID_MANUSCRIPT)
            (asserts! (is-valid-advance chapter-advance) ERR_INVALID_ADVANCE)
            (asserts! (is-valid-chapter-id chapter-id (get chapter-count manuscript)) ERR_CHAPTER_INVALID)
            (asserts! (is-eq (get author manuscript) tx-sender) ERR_DIRECTOR_ONLY)

            (map-set ManuscriptChapters
                { manuscript-id: manuscript-id, chapter-id: chapter-id }
                {
                    chapter-advance: chapter-advance,
                    chapter-draft: chapter-draft,
                    status: "DRAFT_PHASE",
                    published-link: none
                }
            )
            (ok true)
        )
    )
)

(define-public (preorder-manuscript (manuscript-id uint) (back bool) (advance-amount uint))
    (let (
        (manuscript (unwrap! (map-get? BookManuscripts {manuscript-id: manuscript-id}) ERR_INVALID_MANUSCRIPT))
        (current-height (current-block))
        (power (voting-power-from-advance advance-amount))
        (backing (validate-backing back))
    )
        (asserts! (is-valid-manuscript-id manuscript-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (>= advance-amount MIN_READER_ADVANCE) ERR_INSUFFICIENT_ADVANCE)
        (asserts! (<= current-height (get submission-deadline manuscript)) ERR_SUBMISSION_EXPIRED)
        (asserts! (is-none (map-get? ReaderAdvances {manuscript-id: manuscript-id, reader: tx-sender})) ERR_DUPLICATE_ADVANCE)

        (try! (stx-transfer? advance-amount tx-sender (as-contract tx-sender)))

        (map-set ReaderAdvances
            {manuscript-id: manuscript-id, reader: tx-sender}
            {
                advance-amount: advance-amount,
                backs-manuscript: backing,
                preordered-amount: advance-amount
            }
        )

        (let (
            (tallies (accumulate-readers
                backing
                power
                {
                    total-advocates: (get total-advocates manuscript),
                    total-critics: (get total-critics manuscript),
                    total-reader-influence: (get total-reader-influence manuscript)
                }
            ))
        )
            (map-set BookManuscripts
                {manuscript-id: manuscript-id}
                (merge-manuscript-tallies manuscript tallies)
            )
            (ok true)
        )
    )
)

(define-public (publish-chapter (manuscript-id uint) (chapter-id uint) (link (string-ascii 200)))
    (let (
        (manuscript (unwrap! (map-get? BookManuscripts {manuscript-id: manuscript-id}) ERR_INVALID_MANUSCRIPT))
        (chapter (unwrap! (map-get? ManuscriptChapters {manuscript-id: manuscript-id, chapter-id: chapter-id}) ERR_CHAPTER_INVALID))
    )
        (asserts! (is-valid-manuscript-id manuscript-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (is-valid-chapter-id chapter-id (get chapter-count manuscript)) ERR_CHAPTER_INVALID)
        (asserts! (is-eq (get author manuscript) tx-sender) ERR_DIRECTOR_ONLY)
        (asserts! (is-eq chapter-id (get current-chapter manuscript)) ERR_CHAPTER_INVALID)

        (map-set ManuscriptChapters
            {manuscript-id: manuscript-id, chapter-id: chapter-id}
            (merge chapter
                {
                    status: "EDITING_PHASE",
                    published-link: (some link)
                }
            )
        )
        (ok true)
    )
)

(define-public (distribute-chapter-advance (manuscript-id uint) (chapter-id uint))
    (let (
        (manuscript (unwrap! (map-get? BookManuscripts {manuscript-id: manuscript-id}) ERR_INVALID_MANUSCRIPT))
        (chapter (unwrap! (map-get? ManuscriptChapters {manuscript-id: manuscript-id, chapter-id: chapter-id}) ERR_CHAPTER_INVALID))
    )
        (asserts! (is-valid-manuscript-id manuscript-id) ERR_INVALID_MANUSCRIPT)
        (asserts! (is-valid-chapter-id chapter-id (get chapter-count manuscript)) ERR_CHAPTER_INVALID)
        (asserts! (is-publishing-director) ERR_DIRECTOR_ONLY)

        (try! (as-contract (stx-transfer? (get chapter-advance chapter) tx-sender (get author manuscript))))

        (map-set ManuscriptChapters
            {manuscript-id: manuscript-id, chapter-id: chapter-id}
            (merge chapter {status: "RELEASED"})
        )

        (map-set BookManuscripts
            {manuscript-id: manuscript-id}
            (merge manuscript
                {
                    current-chapter: (+ chapter-id u1),
                    status: (if (>= (+ chapter-id u1) (get chapter-count manuscript))
                        "BESTSELLER"
                        "SERIALIZED"
                    )
                }
            )
        )
        (ok true)
    )
)

;; Read-only view functions
(define-read-only (get-manuscript (manuscript-id uint))
    (map-get? BookManuscripts {manuscript-id: manuscript-id})
)

(define-read-only (get-chapter (manuscript-id uint) (chapter-id uint))
    (map-get? ManuscriptChapters {manuscript-id: manuscript-id, chapter-id: chapter-id})
)

(define-read-only (get-reader-advance (manuscript-id uint) (reader principal))
    (map-get? ReaderAdvances {manuscript-id: manuscript-id, reader: reader})
)

(define-read-only (get-manuscript-verdict (manuscript-id uint))
    (let ((manuscript (unwrap! (map-get? BookManuscripts {manuscript-id: manuscript-id}) ERR_INVALID_MANUSCRIPT))
          (current-height (current-block)))
        (asserts! (is-valid-manuscript-id manuscript-id) ERR_INVALID_MANUSCRIPT)
        (if (>= current-height (get submission-deadline manuscript))
            (let (
                (total-power (get total-reader-influence manuscript))
                (advocates (get total-advocates manuscript))
            )
                (if (and
                    (> total-power u0)
                    (>= (* advocates u1000) (* total-power READER_THRESHOLD))
                )
                    (ok "ACCEPTED")
                    (ok "DECLINED")
                )
            )
            (ok "QUERY_ACTIVE")
        )
    )
)

(define-read-only (get-manuscript-counter)
    (var-get manuscript-counter)
)

(define-read-only (get-reader-library (reader principal))
    (default-to { total-preordered: u0 } (map-get? ReaderLibraries { reader: reader }))
)