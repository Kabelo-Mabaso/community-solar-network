;; Solar Ownership Manager Contract
;; Manages community solar project investments, energy production monitoring, and credit distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-project-inactive (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-no-shares (err u107))
(define-constant err-invalid-vote (err u108))

;; Project status constants
(define-constant status-funding u1)
(define-constant status-active u2)
(define-constant status-maintenance u3)
(define-constant status-completed u4)

;; Investment tier constants
(define-constant tier-bronze u1)
(define-constant tier-silver u2)
(define-constant tier-gold u3)
(define-constant tier-platinum u4)

;; Data Variables
(define-data-var next-project-id uint u1)
(define-data-var next-distribution-id uint u1)
(define-data-var maintenance-fee-percentage uint u5) ;; 5% for maintenance fund

;; Data Maps
(define-map solar-projects
  uint
  {
    project-id: uint,
    name: (string-ascii 100),
    location: (string-ascii 100),
    organizer: principal,
    total-capacity-kw: uint,
    funding-goal: uint,
    total-raised: uint,
    total-shares: uint,
    status: uint,
    created-at: uint,
    activated-at: uint,
    maintenance-fund: uint
  }
)

(define-map project-investments
  { project-id: uint, investor: principal }
  {
    shares: uint,
    investment-amount: uint,
    tier: uint,
    invested-at: uint,
    total-credits-earned: uint
  }
)

(define-map energy-production
  { project-id: uint, period: uint }
  {
    kwh-produced: uint,
    recorded-at: uint,
    verified: bool,
    reporter: principal
  }
)

(define-map credit-distributions
  uint
  {
    distribution-id: uint,
    project-id: uint,
    period: uint,
    total-credits: uint,
    credits-per-share: uint,
    distributed-at: uint
  }
)

(define-map investor-credits
  { distribution-id: uint, investor: principal }
  {
    credits-earned: uint,
    claimed: bool
  }
)

(define-map maintenance-proposals
  { project-id: uint, proposal-id: uint }
  {
    description: (string-ascii 200),
    cost: uint,
    proposer: principal,
    votes-for: uint,
    votes-against: uint,
    voting-deadline: uint,
    executed: bool,
    approved: bool
  }
)

(define-map maintenance-votes
  { project-id: uint, proposal-id: uint, voter: principal }
  {
    vote: bool,
    shares-voted: uint
  }
)

(define-map investor-profiles
  principal
  {
    name: (string-ascii 100),
    total-invested: uint,
    total-credits-earned: uint,
    projects-count: uint,
    joined-at: uint
  }
)

;; Private Functions
(define-private (calculate-shares (amount uint) (tier uint))
  (let
    (
      (multiplier (if (is-eq tier tier-bronze)
        u10
        (if (is-eq tier tier-silver)
          u25
          (if (is-eq tier tier-gold)
            u50
            u100
          )
        )
      ))
    )
    (/ (* amount multiplier) u1000000)
  )
)

(define-private (calculate-credits-per-share (total-credits uint) (total-shares uint))
  (if (> total-shares u0)
    (/ (* total-credits u1000000) total-shares)
    u0
  )
)

;; Public Functions - Project Management
(define-public (create-project (name (string-ascii 100)) (location (string-ascii 100)) (capacity uint) (funding-goal uint))
  (let
    (
      (project-id (var-get next-project-id))
      (caller tx-sender)
    )
    (asserts! (> funding-goal u0) err-invalid-amount)
    (asserts! (> capacity u0) err-invalid-amount)
    
    (map-set solar-projects project-id {
      project-id: project-id,
      name: name,
      location: location,
      organizer: caller,
      total-capacity-kw: capacity,
      funding-goal: funding-goal,
      total-raised: u0,
      total-shares: u0,
      status: status-funding,
      created-at: stacks-block-height,
      activated-at: u0,
      maintenance-fund: u0
    })
    
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

(define-public (invest-in-project (project-id uint) (amount uint) (tier uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (shares (calculate-shares amount tier))
      (existing-investment (map-get? project-investments { project-id: project-id, investor: caller }))
      (profile (default-to 
        { name: "", total-invested: u0, total-credits-earned: u0, projects-count: u0, joined-at: stacks-block-height }
        (map-get? investor-profiles caller)
      ))
    )
    (asserts! (is-eq (get status project) status-funding) err-project-inactive)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> shares u0) err-invalid-amount)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (match existing-investment
      investment
        (map-set project-investments { project-id: project-id, investor: caller }
          (merge investment {
            shares: (+ (get shares investment) shares),
            investment-amount: (+ (get investment-amount investment) amount)
          })
        )
      (map-set project-investments { project-id: project-id, investor: caller } {
        shares: shares,
        investment-amount: amount,
        tier: tier,
        invested-at: stacks-block-height,
        total-credits-earned: u0
      })
    )
    
    (map-set solar-projects project-id (merge project {
      total-raised: (+ (get total-raised project) amount),
      total-shares: (+ (get total-shares project) shares)
    }))
    
    (map-set investor-profiles caller (merge profile {
      total-invested: (+ (get total-invested profile) amount),
      projects-count: (if (is-none existing-investment) (+ (get projects-count profile) u1) (get projects-count profile))
    }))
    
    (ok shares)
  )
)

(define-public (activate-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-funding) err-project-inactive)
    (asserts! (>= (get total-raised project) (get funding-goal project)) err-insufficient-funds)
    
    (map-set solar-projects project-id (merge project {
      status: status-active,
      activated-at: stacks-block-height
    }))
    (ok true)
  )
)

;; Public Functions - Energy Production
(define-public (record-production (project-id uint) (period uint) (kwh-produced uint))
  (let
    (
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (caller tx-sender)
    )
    (asserts! (is-eq caller (get organizer project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-project-inactive)
    (asserts! (> kwh-produced u0) err-invalid-amount)
    
    (map-set energy-production { project-id: project-id, period: period } {
      kwh-produced: kwh-produced,
      recorded-at: stacks-block-height,
      verified: false,
      reporter: caller
    })
    (ok true)
  )
)

(define-public (verify-production (project-id uint) (period uint))
  (let
    (
      (production (unwrap! (map-get? energy-production { project-id: project-id, period: period }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set energy-production { project-id: project-id, period: period }
      (merge production { verified: true })
    )
    (ok true)
  )
)

(define-public (distribute-credits (project-id uint) (period uint))
  (let
    (
      (distribution-id (var-get next-distribution-id))
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (production (unwrap! (map-get? energy-production { project-id: project-id, period: period }) err-not-found))
      (total-credits (get kwh-produced production))
      (credits-per-share (calculate-credits-per-share total-credits (get total-shares project)))
    )
    (asserts! (is-eq tx-sender (get organizer project)) err-unauthorized)
    (asserts! (get verified production) err-unauthorized)
    (asserts! (> (get total-shares project) u0) err-no-shares)
    
    (map-set credit-distributions distribution-id {
      distribution-id: distribution-id,
      project-id: project-id,
      period: period,
      total-credits: total-credits,
      credits-per-share: credits-per-share,
      distributed-at: stacks-block-height
    })
    
    (var-set next-distribution-id (+ distribution-id u1))
    (ok distribution-id)
  )
)

(define-public (claim-credits (distribution-id uint))
  (let
    (
      (caller tx-sender)
      (distribution (unwrap! (map-get? credit-distributions distribution-id) err-not-found))
      (project-id (get project-id distribution))
      (investment (unwrap! (map-get? project-investments { project-id: project-id, investor: caller }) err-not-found))
      (credits-earned (/ (* (get credits-per-share distribution) (get shares investment)) u1000000))
      (profile (unwrap! (map-get? investor-profiles caller) err-not-found))
    )
    (asserts! (is-none (map-get? investor-credits { distribution-id: distribution-id, investor: caller })) err-already-exists)
    
    (map-set investor-credits { distribution-id: distribution-id, investor: caller } {
      credits-earned: credits-earned,
      claimed: true
    })
    
    (map-set project-investments { project-id: project-id, investor: caller }
      (merge investment { total-credits-earned: (+ (get total-credits-earned investment) credits-earned) })
    )
    
    (map-set investor-profiles caller
      (merge profile { total-credits-earned: (+ (get total-credits-earned profile) credits-earned) })
    )
    
    (ok credits-earned)
  )
)

;; Public Functions - Maintenance
(define-public (create-maintenance-proposal (project-id uint) (proposal-id uint) (description (string-ascii 200)) (cost uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (investment (unwrap! (map-get? project-investments { project-id: project-id, investor: caller }) err-not-found))
    )
    (asserts! (> (get shares investment) u0) err-no-shares)
    (asserts! (> cost u0) err-invalid-amount)
    
    (map-set maintenance-proposals { project-id: project-id, proposal-id: proposal-id } {
      description: description,
      cost: cost,
      proposer: caller,
      votes-for: u0,
      votes-against: u0,
      voting-deadline: (+ stacks-block-height u1440),
      executed: false,
      approved: false
    })
    (ok true)
  )
)

(define-public (vote-maintenance (project-id uint) (proposal-id uint) (vote bool))
  (let
    (
      (caller tx-sender)
      (proposal (unwrap! (map-get? maintenance-proposals { project-id: project-id, proposal-id: proposal-id }) err-not-found))
      (investment (unwrap! (map-get? project-investments { project-id: project-id, investor: caller }) err-not-found))
      (shares (get shares investment))
    )
    (asserts! (is-none (map-get? maintenance-votes { project-id: project-id, proposal-id: proposal-id, voter: caller })) err-already-exists)
    (asserts! (< stacks-block-height (get voting-deadline proposal)) (err u110))
    
    (map-set maintenance-votes { project-id: project-id, proposal-id: proposal-id, voter: caller } {
      vote: vote,
      shares-voted: shares
    })
    
    (map-set maintenance-proposals { project-id: project-id, proposal-id: proposal-id }
      (merge proposal {
        votes-for: (if vote (+ (get votes-for proposal) shares) (get votes-for proposal)),
        votes-against: (if vote (get votes-against proposal) (+ (get votes-against proposal) shares))
      })
    )
    (ok true)
  )
)

(define-public (execute-maintenance (project-id uint) (proposal-id uint))
  (let
    (
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (proposal (unwrap! (map-get? maintenance-proposals { project-id: project-id, proposal-id: proposal-id }) err-not-found))
      (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
    )
    (asserts! (is-eq tx-sender (get organizer project)) err-unauthorized)
    (asserts! (>= stacks-block-height (get voting-deadline proposal)) (err u111))
    (asserts! (not (get executed proposal)) err-already-exists)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) err-invalid-vote)
    (asserts! (>= (get maintenance-fund project) (get cost proposal)) err-insufficient-funds)
    
    (map-set maintenance-proposals { project-id: project-id, proposal-id: proposal-id }
      (merge proposal { executed: true, approved: true })
    )
    
    (map-set solar-projects project-id
      (merge project { maintenance-fund: (- (get maintenance-fund project) (get cost proposal)) })
    )
    
    (try! (as-contract (stx-transfer? (get cost proposal) tx-sender (get organizer project))))
    (ok true)
  )
)

(define-public (contribute-to-maintenance (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? solar-projects project-id) err-not-found))
      (caller tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (map-set solar-projects project-id
      (merge project { maintenance-fund: (+ (get maintenance-fund project) amount) })
    )
    (ok true)
  )
)

;; Public Functions - Profile Management
(define-public (update-investor-profile (name (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (profile (default-to
        { name: "", total-invested: u0, total-credits-earned: u0, projects-count: u0, joined-at: stacks-block-height }
        (map-get? investor-profiles caller)
      ))
    )
    (map-set investor-profiles caller (merge profile { name: name }))
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-project (project-id uint))
  (map-get? solar-projects project-id)
)

(define-read-only (get-investment (project-id uint) (investor principal))
  (map-get? project-investments { project-id: project-id, investor: investor })
)

(define-read-only (get-production (project-id uint) (period uint))
  (map-get? energy-production { project-id: project-id, period: period })
)

(define-read-only (get-distribution (distribution-id uint))
  (map-get? credit-distributions distribution-id)
)

(define-read-only (get-investor-profile (investor principal))
  (map-get? investor-profiles investor)
)

(define-read-only (get-maintenance-proposal (project-id uint) (proposal-id uint))
  (map-get? maintenance-proposals { project-id: project-id, proposal-id: proposal-id })
)

(define-read-only (get-investor-credits (distribution-id uint) (investor principal))
  (map-get? investor-credits { distribution-id: distribution-id, investor: investor })
)

;; title: solar-ownership-manager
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

