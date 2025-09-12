
;; title: Stakeholder Coordination and Communication Smart Contract
;; version: 1.0.0
;; summary: Smart contract for coordinating stakeholders and facilitating communication in real estate development
;; description: This contract manages stakeholder roles, voting mechanisms, communication workflows, 
;;              and decision-making processes for real estate development projects.

;; traits
;;

;; token definitions
;; 

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-STAKEHOLDER-NOT-FOUND (err u201))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u202))
(define-constant ERR-INVALID-PARAMETERS (err u203))
(define-constant ERR-ALREADY-VOTED (err u204))
(define-constant ERR-VOTING-CLOSED (err u205))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u206))
(define-constant ERR-COMMUNICATION-NOT-FOUND (err u207))
(define-constant ERR-DISPUTE-NOT-FOUND (err u208))
(define-constant ERR-INVALID-ROLE (err u209))
(define-constant ERR-INVALID-PRIORITY (err u210))

;; Stakeholder role definitions
(define-constant ROLE-OWNER "owner")
(define-constant ROLE-DEVELOPER "developer")
(define-constant ROLE-CONTRACTOR "contractor")
(define-constant ROLE-ARCHITECT "architect")
(define-constant ROLE-INVESTOR "investor")
(define-constant ROLE-CONSULTANT "consultant")
(define-constant ROLE-AUTHORITY "authority")
(define-constant ROLE-COMMUNITY "community")

;; Communication types
(define-constant COMM-TYPE-ANNOUNCEMENT "announcement")
(define-constant COMM-TYPE-DISCUSSION "discussion")
(define-constant COMM-TYPE-DECISION "decision")
(define-constant COMM-TYPE-UPDATE "update")
(define-constant COMM-TYPE-ALERT "alert")

;; Priority levels
(define-constant PRIORITY-LOW "low")
(define-constant PRIORITY-MEDIUM "medium")
(define-constant PRIORITY-HIGH "high")
(define-constant PRIORITY-CRITICAL "critical")

;; data vars
(define-data-var stakeholder-counter uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var communication-counter uint u0)
(define-data-var dispute-counter uint u0)
(define-data-var contract-paused bool false)

;; data maps
(define-map stakeholders
  {project-id: uint, stakeholder-id: uint}
  {
    address: principal,
    name: (string-ascii 100),
    role: (string-ascii 30),
    contact-info: (string-ascii 200),
    voting-weight: uint,
    permissions: (list 10 (string-ascii 20)),
    status: (string-ascii 20),
    joined-at: uint,
    last-active: uint
  }
)

(define-map project-stakeholders
  uint
  (list 50 uint)
)

(define-map proposals
  uint
  {
    project-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    proposal-type: (string-ascii 30),
    voting-deadline: uint,
    min-approval-percentage: uint,
    total-votes: uint,
    approval-votes: uint,
    rejection-votes: uint,
    status: (string-ascii 20),
    created-at: uint,
    executed-at: (optional uint)
  }
)

(define-map votes
  {proposal-id: uint, voter: principal}
  {
    vote: bool,
    weight: uint,
    comment: (string-ascii 200),
    voted-at: uint
  }
)

(define-map communications
  uint
  {
    project-id: uint,
    sender: principal,
    title: (string-ascii 100),
    message: (string-ascii 1000),
    communication-type: (string-ascii 20),
    priority: (string-ascii 10),
    recipients: (list 20 principal),
    responses: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map communication-responses
  {communication-id: uint, responder: principal}
  {
    response: (string-ascii 500),
    responded-at: uint
  }
)

(define-map disputes
  uint
  {
    project-id: uint,
    initiator: principal,
    respondent: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    status: (string-ascii 20),
    mediator: (optional principal),
    resolution: (optional (string-ascii 500)),
    created-at: uint,
    resolved-at: (optional uint)
  }
)

(define-map stakeholder-relationships
  {project-id: uint, stakeholder1: uint, stakeholder2: uint}
  {
    relationship-type: (string-ascii 30),
    interaction-frequency: uint,
    collaboration-rating: uint,
    notes: (string-ascii 200)
  }
)

(define-map project-governance
  uint
  {
    voting-threshold: uint,
    proposal-deposit: uint,
    voting-period: uint,
    execution-delay: uint,
    governance-model: (string-ascii 50)
  }
)

;; public functions

;; Register a new stakeholder for a project
(define-public (register-stakeholder 
                (project-id uint)
                (stakeholder-address principal)
                (name (string-ascii 100))
                (role (string-ascii 30))
                (contact-info (string-ascii 200))
                (voting-weight uint)
                (permissions (list 10 (string-ascii 20))))
  (let (
    (stakeholder-id (+ (var-get stakeholder-counter) u1))
    (current-stakeholders (default-to (list) (map-get? project-stakeholders project-id)))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-valid-role role) ERR-INVALID-ROLE)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> voting-weight u0) ERR-INVALID-PARAMETERS)
    
    (map-set stakeholders 
      {project-id: project-id, stakeholder-id: stakeholder-id}
      {
        address: stakeholder-address,
        name: name,
        role: role,
        contact-info: contact-info,
        voting-weight: voting-weight,
        permissions: permissions,
        status: "active",
        joined-at: block-height,
        last-active: block-height
      })
    
    ;; Add stakeholder to project list
    (map-set project-stakeholders project-id 
      (unwrap! (as-max-len? (append current-stakeholders stakeholder-id) u50) ERR-INVALID-PARAMETERS))
    
    (var-set stakeholder-counter stakeholder-id)
    (ok stakeholder-id)
  )
)

;; Create a new proposal for stakeholder voting
(define-public (create-proposal 
                (project-id uint)
                (title (string-ascii 100))
                (description (string-ascii 500))
                (proposal-type (string-ascii 30))
                (voting-period uint)
                (min-approval-percentage uint))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (voting-deadline (+ block-height voting-period))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> voting-period u0) ERR-INVALID-PARAMETERS)
    (asserts! (and (>= min-approval-percentage u1) (<= min-approval-percentage u100)) ERR-INVALID-PARAMETERS)
    
    (map-set proposals proposal-id {
      project-id: project-id,
      title: title,
      description: description,
      proposer: tx-sender,
      proposal-type: proposal-type,
      voting-deadline: voting-deadline,
      min-approval-percentage: min-approval-percentage,
      total-votes: u0,
      approval-votes: u0,
      rejection-votes: u0,
      status: "active",
      created-at: block-height,
      executed-at: none
    })
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal 
                (proposal-id uint)
                (vote bool)
                (comment (string-ascii 200)))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (voter-weight (get-stakeholder-voting-weight (get project-id proposal) tx-sender))
  )
    (asserts! (< block-height (get voting-deadline proposal)) ERR-VOTING-CLOSED)
    (asserts! (is-eq (get status proposal) "active") ERR-VOTING-CLOSED)
    (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)
    (asserts! (> voter-weight u0) ERR-UNAUTHORIZED)
    
    (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
      vote: vote,
      weight: voter-weight,
      comment: comment,
      voted-at: block-height
    })
    
    ;; Update proposal vote counts
    (let (
      (new-total-votes (+ (get total-votes proposal) voter-weight))
      (new-approval-votes (if vote (+ (get approval-votes proposal) voter-weight) (get approval-votes proposal)))
      (new-rejection-votes (if vote (get rejection-votes proposal) (+ (get rejection-votes proposal) voter-weight)))
    )
      (map-set proposals proposal-id 
        (merge proposal {
          total-votes: new-total-votes,
          approval-votes: new-approval-votes,
          rejection-votes: new-rejection-votes
        }))
    )
    
    ;; Check if proposal should be finalized
    (try! (check-and-finalize-proposal proposal-id))
    (ok true)
  )
)

;; Create a communication/message
(define-public (create-communication 
                (project-id uint)
                (title (string-ascii 100))
                (message (string-ascii 1000))
                (communication-type (string-ascii 20))
                (priority (string-ascii 10))
                (recipients (list 20 principal)))
  (let ((communication-id (+ (var-get communication-counter) u1)))
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len message) u0) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-priority priority) ERR-INVALID-PRIORITY)
    
    (map-set communications communication-id {
      project-id: project-id,
      sender: tx-sender,
      title: title,
      message: message,
      communication-type: communication-type,
      priority: priority,
      recipients: recipients,
      responses: u0,
      created-at: block-height,
      updated-at: block-height
    })
    
    (var-set communication-counter communication-id)
    (ok communication-id)
  )
)

;; Respond to a communication
(define-public (respond-to-communication 
                (communication-id uint)
                (response (string-ascii 500)))
  (let (
    (communication (unwrap! (map-get? communications communication-id) ERR-COMMUNICATION-NOT-FOUND))
  )
    (asserts! (> (len response) u0) ERR-INVALID-PARAMETERS)
    (asserts! (is-recipient-or-sender communication-id tx-sender) ERR-UNAUTHORIZED)
    
    (map-set communication-responses 
      {communication-id: communication-id, responder: tx-sender}
      {response: response, responded-at: block-height})
    
    ;; Update response count
    (map-set communications communication-id 
      (merge communication {responses: (+ (get responses communication) u1),
                           updated-at: block-height}))
    (ok true)
  )
)

;; Create a dispute between stakeholders
(define-public (create-dispute 
                (project-id uint)
                (respondent principal)
                (title (string-ascii 100))
                (description (string-ascii 500))
                (category (string-ascii 50)))
  (let ((dispute-id (+ (var-get dispute-counter) u1)))
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMETERS)
    (asserts! (not (is-eq tx-sender respondent)) ERR-INVALID-PARAMETERS)
    
    (map-set disputes dispute-id {
      project-id: project-id,
      initiator: tx-sender,
      respondent: respondent,
      title: title,
      description: description,
      category: category,
      status: "open",
      mediator: none,
      resolution: none,
      created-at: block-height,
      resolved-at: none
    })
    
    (var-set dispute-counter dispute-id)
    (ok dispute-id)
  )
)

;; Assign mediator to dispute
(define-public (assign-mediator 
                (dispute-id uint)
                (mediator principal))
  (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (is-eq (get status dispute) "open") ERR-INVALID-PARAMETERS)
    (asserts! (or (is-eq tx-sender (get initiator dispute)) 
                  (is-eq tx-sender (get respondent dispute))
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    
    (map-set disputes dispute-id 
      (merge dispute {mediator: (some mediator), status: "mediation"}))
    (ok true)
  )
)

;; Resolve dispute
(define-public (resolve-dispute 
                (dispute-id uint)
                (resolution (string-ascii 500)))
  (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (or (is-eq (get status dispute) "mediation") (is-eq (get status dispute) "open")) ERR-INVALID-PARAMETERS)
    (asserts! (or (is-some (get mediator dispute)) 
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    (asserts! (> (len resolution) u0) ERR-INVALID-PARAMETERS)
    
    (map-set disputes dispute-id 
      (merge dispute {
        status: "resolved",
        resolution: (some resolution),
        resolved-at: (some block-height)
      }))
    (ok true)
  )
)

;; Update stakeholder permissions
(define-public (update-stakeholder-permissions 
                (project-id uint)
                (stakeholder-id uint)
                (new-permissions (list 10 (string-ascii 20))))
  (let (
    (stakeholder-key {project-id: project-id, stakeholder-id: stakeholder-id})
    (stakeholder (unwrap! (map-get? stakeholders stakeholder-key) ERR-STAKEHOLDER-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender (get address stakeholder)) 
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    
    (map-set stakeholders stakeholder-key 
      (merge stakeholder {permissions: new-permissions}))
    (ok true)
  )
)

;; Set project governance parameters
(define-public (set-project-governance 
                (project-id uint)
                (voting-threshold uint)
                (proposal-deposit uint)
                (voting-period uint)
                (execution-delay uint)
                (governance-model (string-ascii 50)))
  (begin
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (and (>= voting-threshold u1) (<= voting-threshold u100)) ERR-INVALID-PARAMETERS)
    (asserts! (> voting-period u0) ERR-INVALID-PARAMETERS)
    
    (map-set project-governance project-id {
      voting-threshold: voting-threshold,
      proposal-deposit: proposal-deposit,
      voting-period: voting-period,
      execution-delay: execution-delay,
      governance-model: governance-model
    })
    (ok true)
  )
)

;; read only functions

;; Get stakeholder details
(define-read-only (get-stakeholder (project-id uint) (stakeholder-id uint))
  (map-get? stakeholders {project-id: project-id, stakeholder-id: stakeholder-id})
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get communication details
(define-read-only (get-communication (communication-id uint))
  (map-get? communications communication-id)
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

;; Get project stakeholders
(define-read-only (get-project-stakeholders (project-id uint))
  (map-get? project-stakeholders project-id)
)

;; Get stakeholder vote on proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes {proposal-id: proposal-id, voter: voter})
)

;; Get communication response
(define-read-only (get-communication-response (communication-id uint) (responder principal))
  (map-get? communication-responses {communication-id: communication-id, responder: responder})
)

;; Get project governance settings
(define-read-only (get-project-governance (project-id uint))
  (map-get? project-governance project-id)
)

;; Calculate proposal approval percentage
(define-read-only (calculate-approval-percentage (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND)))
    (if (> (get total-votes proposal) u0)
      (ok (/ (* (get approval-votes proposal) u100) (get total-votes proposal)))
      (ok u0)
    )
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-stakeholders: (var-get stakeholder-counter),
    total-proposals: (var-get proposal-counter),
    total-communications: (var-get communication-counter),
    total-disputes: (var-get dispute-counter),
    contract-paused: (var-get contract-paused)
  }
)

;; private functions

;; Validate stakeholder role
(define-private (is-valid-role (role (string-ascii 30)))
  (or 
    (is-eq role ROLE-OWNER)
    (is-eq role ROLE-DEVELOPER)
    (is-eq role ROLE-CONTRACTOR)
    (is-eq role ROLE-ARCHITECT)
    (is-eq role ROLE-INVESTOR)
    (is-eq role ROLE-CONSULTANT)
    (is-eq role ROLE-AUTHORITY)
    (is-eq role ROLE-COMMUNITY)
  )
)

;; Validate priority level
(define-private (is-valid-priority (priority (string-ascii 10)))
  (or 
    (is-eq priority PRIORITY-LOW)
    (is-eq priority PRIORITY-MEDIUM)
    (is-eq priority PRIORITY-HIGH)
    (is-eq priority PRIORITY-CRITICAL)
  )
)

;; Get stakeholder voting weight
(define-private (get-stakeholder-voting-weight (project-id uint) (stakeholder-address principal))
  (let ((stakeholder-list (default-to (list) (map-get? project-stakeholders project-id))))
    (fold find-stakeholder-weight stakeholder-list u0)
  )
)

;; Find stakeholder weight helper function
(define-private (find-stakeholder-weight (stakeholder-id uint) (acc uint))
  (if (> acc u0)
    acc
    (let ((stakeholder (map-get? stakeholders {project-id: u1, stakeholder-id: stakeholder-id})))
      (match stakeholder
        s (if (is-eq (get address s) tx-sender) (get voting-weight s) acc)
        acc
      )
    )
  )
)

;; Check if user is recipient or sender of communication
(define-private (is-recipient-or-sender (communication-id uint) (user principal))
  (let ((communication (unwrap! (map-get? communications communication-id) false)))
    (or 
      (is-eq user (get sender communication))
      (is-some (index-of (get recipients communication) user))
    )
  )
)

;; Check and finalize proposal if conditions are met
(define-private (check-and-finalize-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (approval-percentage (unwrap! (calculate-approval-percentage proposal-id) ERR-INVALID-PARAMETERS))
  )
    (if (>= approval-percentage (get min-approval-percentage proposal))
      (begin
        (map-set proposals proposal-id 
          (merge proposal {status: "approved", executed-at: (some block-height)}))
        (ok true)
      )
      (if (>= block-height (get voting-deadline proposal))
        (begin
          (map-set proposals proposal-id 
            (merge proposal {status: "rejected"}))
          (ok true)
        )
        (ok true)
      )
    )
  )
)

