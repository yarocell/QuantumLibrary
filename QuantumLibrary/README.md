# QuantumLibrary 📚

A decentralized book publishing platform built on the Stacks blockchain, enabling collaborative literature creation through chapter-based releases and reader community consensus.

## Overview

QuantumLibrary is a smart contract system that revolutionizes book publishing by facilitating manuscript submissions, reader-driven funding decisions, and serialized chapter releases through decentralized governance. Authors submit manuscripts with compelling premises, readers provide advance funding while evaluating concepts, and books are published chapter-by-chapter with verifiable content delivery and transparent compensation.

## Key Features

- **Decentralized Publishing**: Authors can submit manuscripts directly to the platform without traditional gatekeepers
- **Reader-Powered Funding**: Readers preorder and vote on manuscripts with STX token advances
- **Serialized Releases**: Books are published incrementally, chapter-by-chapter
- **Publishing Director Oversight**: A designated authority distributes advances upon chapter publication
- **On-Chain Literary Ecosystem**: All submissions, reader feedback, and publications are transparently recorded

## Core Concepts

### Book Manuscripts

A manuscript represents a complete book proposal with the following properties:

- **Premise Hook**: Compelling story concept or thesis (min 15 characters)
- **Outline Summary**: Detailed book structure and content overview (min 40 characters)
- **Total Advance**: Maximum 1,200,000,000 microSTX
- **Chapter Count**: 1-8 chapters for serialized release
- **Status Lifecycle**: QUERY_PHASE → SERIALIZED → BESTSELLER (or DECLINED)

### Manuscript Chapters

Each manuscript consists of individual chapters that are:

- Written with specific advances and draft descriptions
- Published sequentially from chapter 0 to n-1
- Released with published links to full content
- Compensated only after publishing director distribution

### Reader Preorder Process

1. **Submission Window**: 1,440 blocks (~15 days) for readers to preorder and vote
2. **Minimum Advance**: 500 microSTX per reader contribution
3. **Voting Power**: 1:1 ratio with advance amount
4. **Acceptance Threshold**: 75% backing rate from participating readers
5. **Advance Reservation**: Tokens are locked in the contract during submission period

## Contract Functions

### Public Functions

#### `submit-manuscript`
```clarity
(submit-manuscript 
  (premise-hook (string-ascii 100))
  (outline-summary (string-ascii 500))
  (total-advance uint)
  (chapter-count uint))
```
Submit a new manuscript for reader consideration. Returns the manuscript ID.

**Requirements:**
- Premise hook ≥ 15 characters
- Outline summary ≥ 40 characters
- Total advance between 1 and 1,200,000,000 microSTX
- Chapter count between 1 and 8

**Example:**
```clarity
(submit-manuscript
  "The Blockchain Chronicles: A Dystopian Tale of Digital Freedom"
  "In a world where central banks control consciousness through neural implants, a group of cryptographers discovers an ancient blockchain that holds the key to human liberation. Each chapter follows their journey through cyber-warfare, philosophical debates about freedom, and the ultimate showdown with the System."
  u60000000
  u6)
```

#### `write-chapter`
```clarity
(write-chapter
  (manuscript-id uint)
  (chapter-id uint)
  (chapter-advance uint)
  (chapter-draft (string-ascii 200)))
```
Write specifications for a specific chapter. Only the author can write chapters for their manuscript.

**Requirements:**
- Valid manuscript ID
- Chapter ID within manuscript's chapter count
- Chapter draft ≥ 40 characters
- Called by manuscript author

**Example:**
```clarity
(write-chapter
  u1
  u0
  u10000000
  "Chapter 1: The Genesis Block. Maya discovers her grandmother's encrypted diary containing coordinates to the first blockchain node. 8,500 words. Themes: discovery, legacy, technological mysticism.")
```

#### `preorder-manuscript`
```clarity
(preorder-manuscript
  (manuscript-id uint)
  (back bool)
  (advance-amount uint))
```
Preorder a manuscript with STX advance while voting on its potential. Tokens are locked in the contract.

**Requirements:**
- Advance amount ≥ 500 microSTX
- Submission window still open
- Reader hasn't already preordered this manuscript
- Valid manuscript ID

**Example:**
```clarity
(preorder-manuscript
  u1      ;; manuscript-id
  true    ;; back the manuscript
  u3000)  ;; advance amount in microSTX
```

#### `publish-chapter`
```clarity
(publish-chapter
  (manuscript-id uint)
  (chapter-id uint)
  (link (string-ascii 200)))
```
Publish a chapter with a link to the full content. Only authors can publish chapters for their manuscripts.

**Requirements:**
- Valid manuscript and chapter IDs
- Chapter matches current publication phase
- Called by manuscript author

**Example:**
```clarity
(publish-chapter
  u1
  u0
  "https://arweave.net/abc123... - Chapter 1: The Genesis Block - 8,472 words - Published: 2024-11-25")
```

#### `distribute-chapter-advance`
```clarity
(distribute-chapter-advance
  (manuscript-id uint)
  (chapter-id uint))
```
Release advance to author upon chapter publication. Only the Publishing Director can distribute advances.

**Requirements:**
- Valid manuscript and chapter IDs
- Called by Publishing Director
- Transfers chapter advance from contract to author
- Advances to next chapter or marks manuscript as BESTSELLER

### Read-Only Functions

#### `get-manuscript`
Returns complete manuscript information including reader voting tallies and current status.

#### `get-chapter`
Returns chapter details including advance, draft description, status, and published link.

#### `get-reader-advance`
Returns a reader's preorder and backing decision for a specific manuscript.

#### `get-manuscript-verdict`
Calculates the current verdict for a manuscript submission:
- **QUERY_ACTIVE**: Submission period still in progress
- **ACCEPTED**: Passed threshold with ≥75% reader backing
- **DECLINED**: Failed to meet backing threshold

#### `get-manuscript-counter`
Returns the total number of manuscripts submitted.

#### `get-reader-library`
Returns reader's library information including total preordered amount.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 1000 | ERR_DIRECTOR_ONLY | Action requires Publishing Director or Author privileges |
| 1001 | ERR_INVALID_MANUSCRIPT | Manuscript ID doesn't exist |
| 1002 | ERR_DUPLICATE_ADVANCE | Reader already preordered this manuscript |
| 1003 | ERR_INSUFFICIENT_ADVANCE | Advance below minimum requirement |
| 1004 | ERR_SUBMISSION_EXPIRED | Submission window has closed |
| 1005 | ERR_CHAPTER_INVALID | Chapter ID invalid or out of sequence |
| 1006 | ERR_MANUSCRIPT_NOT_ACCEPTED | Manuscript not accepted by readers |
| 1007 | ERR_INVALID_ADVANCE | Advance exceeds maximum or is zero |
| 1008 | ERR_INVALID_CHAPTER_COUNT | Chapter count outside 1-8 range |
| 1009 | ERR_INVALID_PREMISE | Premise hook too short |
| 1010 | ERR_INVALID_OUTLINE | Outline summary too short |
