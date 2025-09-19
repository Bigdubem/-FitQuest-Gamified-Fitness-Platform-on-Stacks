;; FitQuest - Gamified Fitness and Wellness Tracking Platform
;; A blockchain-based platform for fitness challenges, workout tracking,
;; and health milestone rewards with community engagement

;; Contract constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-insufficient-tokens (err u105))

;; Token constants
(define-constant token-name "FitQuest Wellness Token")
(define-constant token-symbol "FWT")
(define-constant token-decimals u6)
(define-constant token-max-supply u75000000000) ;; 75k tokens with 6 decimals

;; Reward amounts (in micro-tokens)
(define-constant reward-workout u4000000) ;; 4 FWT
(define-constant reward-challenge u10000000) ;; 10 FWT
(define-constant reward-streak u6000000) ;; 6 FWT
(define-constant reward-milestone u18000000) ;; 18 FWT
(define-constant reward-coach u12000000) ;; 12 FWT

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var next-workout-id uint u1)
(define-data-var next-challenge-id uint u1)
(define-data-var next-program-id uint u1)

;; Token balances
(define-map token-balances principal uint)

;; Fitness profiles
(define-map fitness-profiles
  principal
  {
    username: (string-ascii 32),
    fitness-level: uint, ;; 1-10
    total-workouts: uint,
    total-minutes: uint,
    challenges-completed: uint,
    current-streak: uint,
    longest-streak: uint,
    fitness-score: uint,
    join-date: uint,
    last-workout: uint
  }
)

;; Workout categories
(define-map workout-categories
  (string-ascii 24)
  {
    category-type: (string-ascii 16), ;; "cardio", "strength", "flexibility", "sports"
    base-points: uint,
    difficulty-multiplier: uint, ;; 1-3
    active: bool
  }
)

;; Workout sessions
(define-map workout-sessions
  uint
  {
    user: principal,
    workout-type: (string-ascii 24),
    duration-minutes: uint,
    intensity: uint, ;; 1-5
    calories-burned: uint,
    notes: (string-ascii 128),
    date-logged: uint,
    verified: bool
  }
)

;; Fitness challenges
(define-map fitness-challenges
  uint
  {
    creator: principal,
    title: (string-ascii 64),
    description: (string-ascii 200),
    challenge-type: (string-ascii 16), ;; "distance", "time", "frequency", "weight"
    target-value: uint,
    duration-days: uint,
    participants: uint,
    max-participants: uint,
    start-date: uint,
    end-date: uint,
    reward-pool: uint,
    active: bool
  }
)

;; Challenge participation
(define-map challenge-participation
  { challenge-id: uint, participant: principal }
  {
    join-date: uint,
    current-progress: uint,
    completed: bool,
    final-score: uint
  }
)

;; Training programs
(define-map training-programs
  uint
  {
    coach: principal,
    program-name: (string-ascii 64),
    program-type: (string-ascii 16), ;; "weight-loss", "muscle-gain", "endurance", "general"
    duration-weeks: uint,
    difficulty: uint, ;; 1-5
    weekly-sessions: uint,
    enrolled-users: uint,
    max-enrollment: uint,
    program-fee: uint,
    active: bool
  }
)

;; Program enrollment
(define-map program-enrollment
  { program-id: uint, user: principal }
  {
    enrollment-date: uint,
    weeks-completed: uint,
    sessions-completed: uint,
    progress-score: uint,
    completed: bool
  }
)

;; Fitness milestones
(define-map fitness-milestones
  { user: principal, milestone: (string-ascii 32) }
  {
    achievement-date: uint,
    milestone-value: uint,
    reward-earned: uint
  }
)

;; Helper function to get or create profile
(define-private (get-or-create-profile (user principal))
  (match (map-get? fitness-profiles user)
    profile profile
    {
      username: "",
      fitness-level: u1,
      total-workouts: u0,
      total-minutes: u0,
      challenges-completed: u0,
      current-streak: u0,
      longest-streak: u0,
      fitness-score: u0,
      join-date: stacks-block-height,
      last-workout: u0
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

;; Initialize workout categories
(define-public (init-workout-categories)
  (begin
    (map-set workout-categories "running" {category-type: "cardio", base-points: u15, difficulty-multiplier: u2, active: true})
    (map-set workout-categories "cycling" {category-type: "cardio", base-points: u12, difficulty-multiplier: u2, active: true})
    (map-set workout-categories "weightlifting" {category-type: "strength", base-points: u20, difficulty-multiplier: u3, active: true})
    (map-set workout-categories "yoga" {category-type: "flexibility", base-points: u10, difficulty-multiplier: u1, active: true})
    (map-set workout-categories "swimming" {category-type: "cardio", base-points: u18, difficulty-multiplier: u3, active: true})
    (map-set workout-categories "basketball" {category-type: "sports", base-points: u16, difficulty-multiplier: u2, active: true})
    (map-set workout-categories "pilates" {category-type: "strength", base-points: u14, difficulty-multiplier: u2, active: true})
    (print {action: "workout-categories-initialized"})
    (ok true)
  )
)

;; Log workout session
(define-public (log-workout (workout-type (string-ascii 24)) (duration-minutes uint) (intensity uint) 
                           (calories-burned uint) (notes (string-ascii 128)))
  (let (
    (workout-id (var-get next-workout-id))
    (category (unwrap! (map-get? workout-categories workout-type) err-not-found))
    (profile (get-or-create-profile tx-sender))
    (points-earned (* (get base-points category) (get difficulty-multiplier category) intensity))
    (is-consecutive (< (- stacks-block-height (get last-workout profile)) u144)) ;; Within 1 day
  )
    (asserts! (> duration-minutes u0) err-invalid-input)
    (asserts! (and (>= intensity u1) (<= intensity u5)) err-invalid-input)
    (asserts! (get active category) err-invalid-input)
    
    ;; Create workout record
    (map-set workout-sessions workout-id {
      user: tx-sender,
      workout-type: workout-type,
      duration-minutes: duration-minutes,
      intensity: intensity,
      calories-burned: calories-burned,
      notes: notes,
      date-logged: stacks-block-height,
      verified: false
    })
    
    ;; Update profile with streak calculation
    (let (
      (new-streak (if is-consecutive (+ (get current-streak profile) u1) u1))
      (new-longest (if (> new-streak (get longest-streak profile)) new-streak (get longest-streak profile)))
    )
      (map-set fitness-profiles tx-sender
        (merge profile {
          total-workouts: (+ (get total-workouts profile) u1),
          total-minutes: (+ (get total-minutes profile) duration-minutes),
          current-streak: new-streak,
          longest-streak: new-longest,
          fitness-score: (+ (get fitness-score profile) points-earned),
          fitness-level: (+ (get fitness-level profile) (/ points-earned u50)),
          last-workout: stacks-block-height
        })
      )
      
      ;; Award workout tokens
      (try! (mint-tokens tx-sender reward-workout))
      
      ;; Streak bonus
      (if (>= new-streak u7)
        (begin
          (try! (mint-tokens tx-sender reward-streak))
          true
        )
        true
      )
    )
    
    (var-set next-workout-id (+ workout-id u1))
    (print {action: "workout-logged", workout-id: workout-id, user: tx-sender, points: points-earned})
    (ok workout-id)
  )
)

;; Create fitness challenge
(define-public (create-fitness-challenge (title (string-ascii 64)) (description (string-ascii 200))
                                        (challenge-type (string-ascii 16)) (target-value uint) (duration-days uint) (max-participants uint))
  (let (
    (challenge-id (var-get next-challenge-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> target-value u0) err-invalid-input)
    (asserts! (and (>= duration-days u1) (<= duration-days u90)) err-invalid-input)
    (asserts! (> max-participants u0) err-invalid-input)
    (asserts! (>= (get fitness-level profile) u3) err-unauthorized)
    
    (map-set fitness-challenges challenge-id {
      creator: tx-sender,
      title: title,
      description: description,
      challenge-type: challenge-type,
      target-value: target-value,
      duration-days: duration-days,
      participants: u0,
      max-participants: max-participants,
      start-date: stacks-block-height,
      end-date: (+ stacks-block-height duration-days),
      reward-pool: u0,
      active: true
    })
    
    (var-set next-challenge-id (+ challenge-id u1))
    (print {action: "fitness-challenge-created", challenge-id: challenge-id, creator: tx-sender})
    (ok challenge-id)
  )
)

;; Join fitness challenge
(define-public (join-fitness-challenge (challenge-id uint))
  (let (
    (challenge (unwrap! (map-get? fitness-challenges challenge-id) err-not-found))
  )
    (asserts! (get active challenge) err-invalid-input)
    (asserts! (< stacks-block-height (get end-date challenge)) err-invalid-input)
    (asserts! (< (get participants challenge) (get max-participants challenge)) err-invalid-input)
    (asserts! (not (is-eq tx-sender (get creator challenge))) err-unauthorized)
    (asserts! (is-none (map-get? challenge-participation {challenge-id: challenge-id, participant: tx-sender})) err-already-exists)
    
    ;; Add participant
    (map-set challenge-participation {challenge-id: challenge-id, participant: tx-sender} {
      join-date: stacks-block-height,
      current-progress: u0,
      completed: false,
      final-score: u0
    })
    
    ;; Update challenge participant count
    (map-set fitness-challenges challenge-id
      (merge challenge {participants: (+ (get participants challenge) u1)})
    )
    
    (print {action: "challenge-joined", challenge-id: challenge-id, participant: tx-sender})
    (ok true)
  )
)

;; Update challenge progress
(define-public (update-challenge-progress (challenge-id uint) (progress-value uint))
  (let (
    (challenge (unwrap! (map-get? fitness-challenges challenge-id) err-not-found))
    (participation (unwrap! (map-get? challenge-participation {challenge-id: challenge-id, participant: tx-sender}) err-not-found))
  )
    (asserts! (get active challenge) err-invalid-input)
    (asserts! (< stacks-block-height (get end-date challenge)) err-invalid-input)
    (asserts! (> progress-value (get current-progress participation)) err-invalid-input)
    
    ;; Update progress
    (map-set challenge-participation {challenge-id: challenge-id, participant: tx-sender}
      (merge participation {current-progress: progress-value})
    )
    
    ;; Check if target reached
    (if (>= progress-value (get target-value challenge))
      (begin
        (map-set challenge-participation {challenge-id: challenge-id, participant: tx-sender}
          (merge participation {completed: true, final-score: progress-value})
        )
        
        ;; Update user profile
        (let ((profile (get-or-create-profile tx-sender)))
          (map-set fitness-profiles tx-sender
            (merge profile {challenges-completed: (+ (get challenges-completed profile) u1)})
          )
        )
        
        ;; Award challenge completion tokens
        (try! (mint-tokens tx-sender reward-challenge))
        true
      )
      true
    )
    
    (print {action: "challenge-progress-updated", challenge-id: challenge-id, participant: tx-sender, progress: progress-value})
    (ok true)
  )
)

;; Create training program
(define-public (create-training-program (program-name (string-ascii 64)) (program-type (string-ascii 16))
                                       (duration-weeks uint) (difficulty uint) (weekly-sessions uint) (max-enrollment uint) (program-fee uint))
  (let (
    (program-id (var-get next-program-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len program-name) u0) err-invalid-input)
    (asserts! (and (>= difficulty u1) (<= difficulty u5)) err-invalid-input)
    (asserts! (and (>= duration-weeks u1) (<= duration-weeks u52)) err-invalid-input)
    (asserts! (> weekly-sessions u0) err-invalid-input)
    (asserts! (>= (get fitness-level profile) u5) err-unauthorized)
    (asserts! (>= (get total-workouts profile) u50) err-unauthorized)
    
    (map-set training-programs program-id {
      coach: tx-sender,
      program-name: program-name,
      program-type: program-type,
      duration-weeks: duration-weeks,
      difficulty: difficulty,
      weekly-sessions: weekly-sessions,
      enrolled-users: u0,
      max-enrollment: max-enrollment,
      program-fee: program-fee,
      active: true
    })
    
    (var-set next-program-id (+ program-id u1))
    (print {action: "training-program-created", program-id: program-id, coach: tx-sender})
    (ok program-id)
  )
)

;; Enroll in training program
(define-public (enroll-in-program (program-id uint))
  (let (
    (program (unwrap! (map-get? training-programs program-id) err-not-found))
  )
    (asserts! (get active program) err-invalid-input)
    (asserts! (< (get enrolled-users program) (get max-enrollment program)) err-invalid-input)
    (asserts! (not (is-eq tx-sender (get coach program))) err-unauthorized)
    (asserts! (is-none (map-get? program-enrollment {program-id: program-id, user: tx-sender})) err-already-exists)
    
    ;; Enroll user
    (map-set program-enrollment {program-id: program-id, user: tx-sender} {
      enrollment-date: stacks-block-height,
      weeks-completed: u0,
      sessions-completed: u0,
      progress-score: u0,
      completed: false
    })
    
    ;; Update program enrollment count
    (map-set training-programs program-id
      (merge program {enrolled-users: (+ (get enrolled-users program) u1)})
    )
    
    (print {action: "program-enrolled", program-id: program-id, user: tx-sender})
    (ok true)
  )
)

;; Complete training session
(define-public (complete-program-session (program-id uint) (session-score uint))
  (let (
    (program (unwrap! (map-get? training-programs program-id) err-not-found))
    (enrollment (unwrap! (map-get? program-enrollment {program-id: program-id, user: tx-sender}) err-not-found))
  )
    (asserts! (get active program) err-invalid-input)
    (asserts! (not (get completed enrollment)) err-invalid-input)
    (asserts! (<= session-score u100) err-invalid-input)
    
    ;; Update enrollment progress
    (let (
      (new-sessions (+ (get sessions-completed enrollment) u1))
      (total-sessions (* (get duration-weeks program) (get weekly-sessions program)))
      (new-progress (+ (get progress-score enrollment) session-score))
    )
      (map-set program-enrollment {program-id: program-id, user: tx-sender}
        (merge enrollment {
          sessions-completed: new-sessions,
          progress-score: new-progress
        })
      )
      
      ;; Check if program completed
      (if (>= new-sessions total-sessions)
        (begin
          (map-set program-enrollment {program-id: program-id, user: tx-sender}
            (merge enrollment {completed: true})
          )
          ;; Award coach tokens
          (try! (mint-tokens (get coach program) reward-coach))
          true
        )
        true
      )
    )
    
    (print {action: "program-session-completed", program-id: program-id, user: tx-sender, score: session-score})
    (ok true)
  )
)

;; Claim fitness milestone
(define-public (claim-fitness-milestone (milestone (string-ascii 32)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-none (map-get? fitness-milestones {user: tx-sender, milestone: milestone})) err-already-exists)
    
    ;; Check milestone requirements
    (let (
      (milestone-met
        (if (is-eq milestone "workout-warrior-50") (>= (get total-workouts profile) u50)
        (if (is-eq milestone "workout-warrior-100") (>= (get total-workouts profile) u100)
        (if (is-eq milestone "time-master-1000") (>= (get total-minutes profile) u1000)
        (if (is-eq milestone "streak-legend-30") (>= (get longest-streak profile) u30)
        (if (is-eq milestone "challenge-champion-5") (>= (get challenges-completed profile) u5)
        false))))))
    )
      (asserts! milestone-met err-unauthorized)
      
      ;; Record milestone
      (map-set fitness-milestones {user: tx-sender, milestone: milestone} {
        achievement-date: stacks-block-height,
        milestone-value: (get fitness-score profile),
        reward-earned: reward-milestone
      })
      
      ;; Award milestone tokens
      (try! (mint-tokens tx-sender reward-milestone))
      
      (print {action: "fitness-milestone-claimed", user: tx-sender, milestone: milestone})
      (ok true)
    )
  )
)

;; Update username
(define-public (update-username (new-username (string-ascii 32)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len new-username) u0) err-invalid-input)
    (map-set fitness-profiles tx-sender (merge profile {username: new-username}))
    (print {action: "username-updated", user: tx-sender, username: new-username})
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-fitness-profile (user principal))
  (map-get? fitness-profiles user)
)

(define-read-only (get-workout-category (workout-type (string-ascii 24)))
  (map-get? workout-categories workout-type)
)

(define-read-only (get-workout-session (workout-id uint))
  (map-get? workout-sessions workout-id)
)

(define-read-only (get-fitness-challenge (challenge-id uint))
  (map-get? fitness-challenges challenge-id)
)

(define-read-only (get-challenge-participation (challenge-id uint) (participant principal))
  (map-get? challenge-participation {challenge-id: challenge-id, participant: participant})
)

(define-read-only (get-training-program (program-id uint))
  (map-get? training-programs program-id)
)

(define-read-only (get-program-enrollment (program-id uint) (user principal))
  (map-get? program-enrollment {program-id: program-id, user: user})
)

(define-read-only (get-fitness-milestone (user principal) (milestone (string-ascii 32)))
  (map-get? fitness-milestones {user: user, milestone: milestone})
)

;; Admin functions
(define-public (verify-workout (workout-id uint))
  (let (
    (workout (unwrap! (map-get? workout-sessions workout-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set workout-sessions workout-id (merge workout {verified: true}))
    (print {action: "workout-verified", workout-id: workout-id})
    (ok true)
  )
)

(define-public (add-workout-category (workout-type (string-ascii 24)) (category-type (string-ascii 16))
                                    (base-points uint) (difficulty-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len workout-type) u0) err-invalid-input)
    (asserts! (> base-points u0) err-invalid-input)
    (asserts! (and (>= difficulty-multiplier u1) (<= difficulty-multiplier u3)) err-invalid-input)
    
    (map-set workout-categories workout-type {
      category-type: category-type,
      base-points: base-points,
      difficulty-multiplier: difficulty-multiplier,
      active: true
    })
    
    (print {action: "workout-category-added", workout-type: workout-type})
    (ok true)
  )
)