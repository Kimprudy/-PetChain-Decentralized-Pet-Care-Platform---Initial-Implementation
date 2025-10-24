;; PetChain - Decentralized Pet Care Platform
;; A comprehensive blockchain-based pet platform that tracks pet health,
;; rewards responsible ownership, and builds pet care communities

;; Contract constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-insufficient-tokens (err u105))
(define-constant err-pet-not-owned (err u106))
(define-constant err-invalid-age (err u107))

;; Token constants
(define-constant token-name "PetChain Care Token")
(define-constant token-symbol "PCT")
(define-constant token-decimals u6)
(define-constant token-max-supply u2500000000000) ;; 2.5 million tokens with 6 decimals

;; Reward amounts (in micro-tokens)
(define-constant reward-pet-registration u50000000) ;; 50 PCT
(define-constant reward-health-checkup u40000000) ;; 40 PCT
(define-constant reward-vaccination u65000000) ;; 65 PCT
(define-constant reward-care-tip u25000000) ;; 25 PCT
(define-constant reward-adoption u150000000) ;; 150 PCT

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var next-pet-id uint u1)
(define-data-var next-care-id uint u1)
(define-data-var next-tip-id uint u1)

;; Token balances
(define-map token-balances principal uint)

;; Pet breeds registry
(define-map pet-breeds
  uint
  {
    species: (string-ascii 32),
    breed-name: (string-ascii 64),
    size-category: (string-ascii 16), ;; "small", "medium", "large"
    care-difficulty: uint, ;; 1-5
    average-lifespan: uint,
    common-health-issues: (string-ascii 256),
    verified: bool
  }
)

;; Pet owner profiles
(define-map owner-profiles
  principal
  {
    username: (string-ascii 32),
    experience-level: uint, ;; 1-10
    pets-owned: uint,
    care-records: uint,
    tips-shared: uint,
    adoptions-facilitated: uint,
    reputation-score: uint,
    join-date: uint,
    last-activity: uint
  }
)

;; Pet registry
(define-map pets
  uint
  {
    owner: principal,
    pet-name: (string-ascii 64),
    breed-id: uint,
    age-months: uint,
    gender: (string-ascii 8),
    weight-kg: uint,
    microchip-id: (optional (string-ascii 32)),
    registration-date: uint,
    last-checkup: (optional uint),
    vaccination-status: bool,
    health-score: uint, ;; 1-10
    active: bool
  }
)

;; Health records
(define-map health-records
  uint
  {
    pet-id: uint,
    record-type: (string-ascii 32), ;; "checkup", "vaccination", "treatment", "emergency"
    vet-clinic: (string-ascii 128),
    date: uint,
    diagnosis: (string-ascii 500),
    treatment: (string-ascii 500),
    medication: (string-ascii 256),
    follow-up-needed: bool,
    cost: uint,
    verified: bool
  }
)

;; Care activities
(define-map care-activities
  { pet-id: uint, activity-date: uint }
  {
    activity-type: (string-ascii 32), ;; "feeding", "exercise", "grooming", "training"
    duration-minutes: uint,
    notes: (string-ascii 300),
    photo-hash: (optional (buff 32)),
    mood-rating: uint, ;; 1-10
    logged-by: principal
  }
)

;; Pet care tips
(define-map care-tips
  uint
  {
    author: principal,
    title: (string-ascii 128),
    content: (string-ascii 1000),
    category: (string-ascii 32), ;; "health", "training", "nutrition", "grooming"
    target-species: (string-ascii 32),
    difficulty-level: uint, ;; 1-5
    helpfulness-votes: uint,
    publication-date: uint,
    verified: bool
  }
)

;; Adoption listings
(define-map adoption-listings
  uint
  {
    pet-id: uint,
    current-owner: principal,
    adoption-fee: uint,
    reason: (string-ascii 256),
    special-needs: (string-ascii 256),
    good-with-kids: bool,
    good-with-pets: bool,
    listing-date: uint,
    adopter: (optional principal),
    adoption-date: (optional uint),
    status: (string-ascii 16) ;; "available", "pending", "adopted"
  }
)

;; Pet insurance tracking
(define-map pet-insurance
  { pet-id: uint }
  {
    provider: (string-ascii 64),
    policy-number: (string-ascii 32),
    coverage-type: (string-ascii 32),
    premium-monthly: uint,
    deductible: uint,
    coverage-limit: uint,
    start-date: uint,
    end-date: uint,
    active: bool
  }
)

;; Vaccination schedules
(define-map vaccination-schedules
  { pet-id: uint, vaccine-type: (string-ascii 32) }
  {
    vaccine-name: (string-ascii 64),
    last-administered: uint,
    next-due: uint,
    frequency-months: uint,
    administered-by: (string-ascii 128),
    completed: bool
  }
)

;; Helper function to get or create owner profile
(define-private (get-or-create-profile (owner principal))
  (match (map-get? owner-profiles owner)
    profile profile
    {
      username: "",
      experience-level: u3,
      pets-owned: u0,
      care-records: u0,
      tips-shared: u0,
      adoptions-facilitated: u0,
      reputation-score: u100,
      join-date: stacks-block-height,
      last-activity: stacks-block-height
    }
  )
)

;; Token functions
(define-read-only (get-name)
  (ok token-name)
)

(define-read-only (get-symbol)
  (ok token-symbol)
)

(define-read-only (get-decimals)
  (ok token-decimals)
)

(define-read-only (get-balance (user principal))
  (ok (default-to u0 (map-get? token-balances user)))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-private (mint-tokens (recipient principal) (amount uint))
  (let (
    (current-balance (default-to u0 (map-get? token-balances recipient)))
    (new-balance (+ current-balance amount))
    (new-total-supply (+ (var-get total-supply) amount))
  )
    (asserts! (<= new-total-supply token-max-supply) err-invalid-input)
    (map-set token-balances recipient new-balance)
    (var-set total-supply new-total-supply)
    (ok amount)
  )
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (sender-balance (default-to u0 (map-get? token-balances sender)))
  )
    (asserts! (is-eq tx-sender sender) err-unauthorized)
    (asserts! (>= sender-balance amount) err-insufficient-tokens)
    (try! (mint-tokens recipient amount))
    (map-set token-balances sender (- sender-balance amount))
    (print {action: "transfer", sender: sender, recipient: recipient, amount: amount, memo: memo})
    (ok true)
  )
)

;; Breed management
(define-public (add-pet-breed (species (string-ascii 32)) (breed-name (string-ascii 64))
                             (size-category (string-ascii 16)) (care-difficulty uint)
                             (average-lifespan uint) (common-health-issues (string-ascii 256)))
  (let (
    (breed-id (var-get next-pet-id))
  )
    (asserts! (> (len species) u0) err-invalid-input)
    (asserts! (> (len breed-name) u0) err-invalid-input)
    (asserts! (and (>= care-difficulty u1) (<= care-difficulty u5)) err-invalid-input)
    (asserts! (> average-lifespan u0) err-invalid-input)
    
    (map-set pet-breeds breed-id {
      species: species,
      breed-name: breed-name,
      size-category: size-category,
      care-difficulty: care-difficulty,
      average-lifespan: average-lifespan,
      common-health-issues: common-health-issues,
      verified: false
    })
    
    (var-set next-pet-id (+ breed-id u1))
    (print {action: "pet-breed-added", breed-id: breed-id, species: species, breed-name: breed-name})
    (ok breed-id)
  )
)

;; Pet registration
(define-public (register-pet (pet-name (string-ascii 64)) (breed-id uint) (age-months uint)
                            (gender (string-ascii 8)) (weight-kg uint) (microchip-id (optional (string-ascii 32))))
  (let (
    (pet-id (var-get next-pet-id))
    (breed (unwrap! (map-get? pet-breeds breed-id) err-not-found))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len pet-name) u0) err-invalid-input)
    (asserts! (> age-months u0) err-invalid-input)
    (asserts! (<= age-months u300) err-invalid-age) ;; Max 25 years
    (asserts! (> weight-kg u0) err-invalid-input)
    
    (map-set pets pet-id {
      owner: tx-sender,
      pet-name: pet-name,
      breed-id: breed-id,
      age-months: age-months,
      gender: gender,
      weight-kg: weight-kg,
      microchip-id: microchip-id,
      registration-date: stacks-block-height,
      last-checkup: none,
      vaccination-status: false,
      health-score: u8,
      active: true
    })
    
    ;; Update owner profile
    (map-set owner-profiles tx-sender
      (merge profile {
        pets-owned: (+ (get pets-owned profile) u1),
        reputation-score: (+ (get reputation-score profile) u10),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award pet registration reward
    (try! (mint-tokens tx-sender reward-pet-registration))
    
    (var-set next-pet-id (+ pet-id u1))
    (print {action: "pet-registered", pet-id: pet-id, owner: tx-sender, pet-name: pet-name})
    (ok pet-id)
  )
)

;; Health record logging
(define-public (log-health-record (pet-id uint) (record-type (string-ascii 32))
                                 (vet-clinic (string-ascii 128)) (diagnosis (string-ascii 500))
                                 (treatment (string-ascii 500)) (medication (string-ascii 256))
                                 (follow-up-needed bool) (cost uint))
  (let (
    (pet (unwrap! (map-get? pets pet-id) err-not-found))
    (record-id (var-get next-care-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq tx-sender (get owner pet)) err-pet-not-owned)
    (asserts! (> (len record-type) u0) err-invalid-input)
    (asserts! (> (len vet-clinic) u0) err-invalid-input)
    (asserts! (> (len diagnosis) u0) err-invalid-input)
    
    (map-set health-records record-id {
      pet-id: pet-id,
      record-type: record-type,
      vet-clinic: vet-clinic,
      date: stacks-block-height,
      diagnosis: diagnosis,
      treatment: treatment,
      medication: medication,
      follow-up-needed: follow-up-needed,
      cost: cost,
      verified: false
    })
    
    ;; Update pet's last checkup
    (if (is-eq record-type "checkup")
      (map-set pets pet-id (merge pet {last-checkup: (some stacks-block-height)}))
      true
    )
    
    ;; Update vaccination status
    (if (is-eq record-type "vaccination")
      (map-set pets pet-id (merge pet {vaccination-status: true}))
      true
    )
    
    ;; Update owner profile
    (map-set owner-profiles tx-sender
      (merge profile {
        care-records: (+ (get care-records profile) u1),
        reputation-score: (+ (get reputation-score profile) u8),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award appropriate rewards
    (if (is-eq record-type "vaccination")
      (begin
        (try! (mint-tokens tx-sender reward-vaccination))
        true
      )
      (if (is-eq record-type "checkup")
        (begin
          (try! (mint-tokens tx-sender reward-health-checkup))
          true
        )
        true
      )
    )
    
    (var-set next-care-id (+ record-id u1))
    (print {action: "health-record-logged", record-id: record-id, pet-id: pet-id, record-type: record-type})
    (ok record-id)
  )
)

;; Care activity logging
(define-public (log-care-activity (pet-id uint) (activity-type (string-ascii 32))
                                 (duration-minutes uint) (notes (string-ascii 300))
                                 (photo-hash (optional (buff 32))) (mood-rating uint))
  (let (
    (pet (unwrap! (map-get? pets pet-id) err-not-found))
    (activity-date (/ stacks-block-height u144)) ;; Daily grouping
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq tx-sender (get owner pet)) err-pet-not-owned)
    (asserts! (> (len activity-type) u0) err-invalid-input)
    (asserts! (> duration-minutes u0) err-invalid-input)
    (asserts! (and (>= mood-rating u1) (<= mood-rating u10)) err-invalid-input)
    
    (map-set care-activities {pet-id: pet-id, activity-date: activity-date} {
      activity-type: activity-type,
      duration-minutes: duration-minutes,
      notes: notes,
      photo-hash: photo-hash,
      mood-rating: mood-rating,
      logged-by: tx-sender
    })
    
    ;; Update owner profile
    (map-set owner-profiles tx-sender
      (merge profile {
        reputation-score: (+ (get reputation-score profile) u3),
        last-activity: stacks-block-height
      })
    )
    
    ;; Small reward for care activity
    (try! (mint-tokens tx-sender u15000000)) ;; 15 PCT
    
    (print {action: "care-activity-logged", pet-id: pet-id, activity-type: activity-type, duration: duration-minutes})
    (ok true)
  )
)

;; Pet care tips sharing
(define-public (share-care-tip (title (string-ascii 128)) (content (string-ascii 1000))
                              (category (string-ascii 32)) (target-species (string-ascii 32)) (difficulty-level uint))
  (let (
    (tip-id (var-get next-tip-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len content) u0) err-invalid-input)
    (asserts! (> (len category) u0) err-invalid-input)
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) err-invalid-input)
    
    (map-set care-tips tip-id {
      author: tx-sender,
      title: title,
      content: content,
      category: category,
      target-species: target-species,
      difficulty-level: difficulty-level,
      helpfulness-votes: u0,
      publication-date: stacks-block-height,
      verified: false
    })
    
    ;; Update author profile
    (map-set owner-profiles tx-sender
      (merge profile {
        tips-shared: (+ (get tips-shared profile) u1),
        reputation-score: (+ (get reputation-score profile) u12),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award care tip reward
    (try! (mint-tokens tx-sender reward-care-tip))
    
    (var-set next-tip-id (+ tip-id u1))
    (print {action: "care-tip-shared", tip-id: tip-id, author: tx-sender, title: title})
    (ok tip-id)
  )
)

;; Adoption system
(define-public (list-for-adoption (pet-id uint) (adoption-fee uint) (reason (string-ascii 256))
                                 (special-needs (string-ascii 256)) (good-with-kids bool) (good-with-pets bool))
  (let (
    (pet (unwrap! (map-get? pets pet-id) err-not-found))
    (listing-id (var-get next-care-id)) ;; Reuse counter
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq tx-sender (get owner pet)) err-pet-not-owned)
    (asserts! (> (len reason) u0) err-invalid-input)
    
    (map-set adoption-listings listing-id {
      pet-id: pet-id,
      current-owner: tx-sender,
      adoption-fee: adoption-fee,
      reason: reason,
      special-needs: special-needs,
      good-with-kids: good-with-kids,
      good-with-pets: good-with-pets,
      listing-date: stacks-block-height,
      adopter: none,
      adoption-date: none,
      status: "available"
    })
    
    ;; Update profile
    (map-set owner-profiles tx-sender (merge profile {last-activity: stacks-block-height}))
    
    (var-set next-care-id (+ listing-id u1))
    (print {action: "pet-listed-for-adoption", listing-id: listing-id, pet-id: pet-id, owner: tx-sender})
    (ok listing-id)
  )
)

;; Pet adoption
(define-public (adopt-pet (listing-id uint))
  (let (
    (listing (unwrap! (map-get? adoption-listings listing-id) err-not-found))
    (pet (unwrap! (map-get? pets (get pet-id listing)) err-not-found))
    (adopter-balance (default-to u0 (map-get? token-balances tx-sender)))
    (current-owner-profile (get-or-create-profile (get current-owner listing)))
    (adopter-profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq (get status listing) "available") err-invalid-input)
    (asserts! (not (is-eq tx-sender (get current-owner listing))) err-unauthorized)
    (asserts! (>= adopter-balance (get adoption-fee listing)) err-insufficient-tokens)
    
    ;; Transfer adoption fee
    (if (> (get adoption-fee listing) u0)
      (begin
        (map-set token-balances tx-sender (- adopter-balance (get adoption-fee listing)))
        (map-set token-balances (get current-owner listing)
                 (+ (default-to u0 (map-get? token-balances (get current-owner listing))) (get adoption-fee listing)))
        true
      )
      true
    )
    
    ;; Transfer pet ownership
    (map-set pets (get pet-id listing) (merge pet {owner: tx-sender}))
    
    ;; Update listing status
    (map-set adoption-listings listing-id
      (merge listing {
        adopter: (some tx-sender),
        adoption-date: (some stacks-block-height),
        status: "adopted"
      })
    )
    
    ;; Update profiles
    (map-set owner-profiles (get current-owner listing)
      (merge current-owner-profile {
        adoptions-facilitated: (+ (get adoptions-facilitated current-owner-profile) u1),
        reputation-score: (+ (get reputation-score current-owner-profile) u20)
      })
    )
    
    (map-set owner-profiles tx-sender
      (merge adopter-profile {
        pets-owned: (+ (get pets-owned adopter-profile) u1),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award adoption reward to both parties
    (try! (mint-tokens (get current-owner listing) reward-adoption))
    (try! (mint-tokens tx-sender reward-adoption))
    
    (print {action: "pet-adopted", listing-id: listing-id, adopter: tx-sender, pet-id: (get pet-id listing)})
    (ok true)
  )
)

;; Vaccination scheduling
(define-public (schedule-vaccination (pet-id uint) (vaccine-type (string-ascii 32))
                                    (vaccine-name (string-ascii 64)) (frequency-months uint)
                                    (administered-by (string-ascii 128)))
  (let (
    (pet (unwrap! (map-get? pets pet-id) err-not-found))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq tx-sender (get owner pet)) err-pet-not-owned)
    (asserts! (> (len vaccine-type) u0) err-invalid-input)
    (asserts! (> (len vaccine-name) u0) err-invalid-input)
    (asserts! (> frequency-months u0) err-invalid-input)
    
    (map-set vaccination-schedules {pet-id: pet-id, vaccine-type: vaccine-type} {
      vaccine-name: vaccine-name,
      last-administered: stacks-block-height,
      next-due: (+ stacks-block-height (* frequency-months u4320)), ;; Approximate months
      frequency-months: frequency-months,
      administered-by: administered-by,
      completed: false
    })
    
    ;; Update profile
    (map-set owner-profiles tx-sender
      (merge profile {
        reputation-score: (+ (get reputation-score profile) u5),
        last-activity: stacks-block-height
      })
    )
    
    (print {action: "vaccination-scheduled", pet-id: pet-id, vaccine-type: vaccine-type})
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-owner-profile (owner principal))
  (map-get? owner-profiles owner)
)

(define-read-only (get-pet-breed (breed-id uint))
  (map-get? pet-breeds breed-id)
)

(define-read-only (get-pet (pet-id uint))
  (map-get? pets pet-id)
)

(define-read-only (get-health-record (record-id uint))
  (map-get? health-records record-id)
)

(define-read-only (get-care-activity (pet-id uint) (activity-date uint))
  (map-get? care-activities {pet-id: pet-id, activity-date: activity-date})
)

(define-read-only (get-care-tip (tip-id uint))
  (map-get? care-tips tip-id)
)

(define-read-only (get-adoption-listing (listing-id uint))
  (map-get? adoption-listings listing-id)
)

(define-read-only (get-vaccination-schedule (pet-id uint) (vaccine-type (string-ascii 32)))
  (map-get? vaccination-schedules {pet-id: pet-id, vaccine-type: vaccine-type})
)

;; Admin functions
(define-public (verify-pet-breed (breed-id uint))
  (let (
    (breed (unwrap! (map-get? pet-breeds breed-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set pet-breeds breed-id (merge breed {verified: true}))
    (print {action: "pet-breed-verified", breed-id: breed-id})
    (ok true)
  )
)

(define-public (update-owner-username (new-username (string-ascii 32)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len new-username) u0) err-invalid-input)
    (map-set owner-profiles tx-sender (merge profile {username: new-username}))
    (print {action: "owner-username-updated", owner: tx-sender, username: new-username})
    (ok true)
  )
)