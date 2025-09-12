
;; title: Project Planning and Milestone Tracking Smart Contract
;; version: 1.0.0
;; summary: Smart contract for managing real estate development projects, milestones, and resource optimization
;; description: This contract provides comprehensive project management capabilities including milestone tracking,
;;              resource allocation, progress monitoring, and timeline optimization for real estate development.

;; traits
;;

;; token definitions
;; 

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-MILESTONE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PARAMETERS (err u103))
(define-constant ERR-PROJECT-COMPLETED (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-MILESTONE-ALREADY-COMPLETED (err u106))
(define-constant ERR-INVALID-STATUS (err u107))
(define-constant ERR-INVALID-PERCENTAGE (err u108))

;; Project status definitions
(define-constant STATUS-PLANNING "planning")
(define-constant STATUS-ACTIVE "active")
(define-constant STATUS-ON-HOLD "on-hold")
(define-constant STATUS-COMPLETED "completed")
(define-constant STATUS-CANCELLED "cancelled")

;; data vars
(define-data-var project-counter uint u0)
(define-data-var milestone-counter uint u0)
(define-data-var total-projects uint u0)
(define-data-var contract-paused bool false)

;; data maps
(define-map projects
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    owner: principal,
    budget: uint,
    allocated-budget: uint,
    duration-months: uint,
    start-block: uint,
    status: (string-ascii 20),
    progress-percentage: uint,
    created-at: uint,
    updated-at: uint,
    location: (string-ascii 200),
    project-type: (string-ascii 50)
  }
)

(define-map milestones
  uint
  {
    project-id: uint,
    name: (string-ascii 100),
    description: (string-ascii 300),
    duration-months: uint,
    budget-allocation: uint,
    target-completion: uint,
    actual-completion: (optional uint),
    status: (string-ascii 20),
    progress-percentage: uint,
    dependencies: (list 10 uint),
    created-at: uint,
    updated-at: uint
  }
)

(define-map project-milestones
  uint
  (list 20 uint)
)

(define-map resource-allocations
  {project-id: uint, resource-type: (string-ascii 50)}
  {
    allocated-amount: uint,
    used-amount: uint,
    allocation-date: uint,
    notes: (string-ascii 200)
  }
)

(define-map project-metrics
  uint
  {
    efficiency-score: uint,
    budget-utilization: uint,
    timeline-adherence: uint,
    quality-score: uint,
    last-calculated: uint
  }
)

(define-map project-permissions
  {project-id: uint, user: principal}
  {
    can-edit: bool,
    can-view: bool,
    can-approve: bool,
    role: (string-ascii 30)
  }
)

;; public functions

;; Create a new real estate development project
(define-public (create-project 
                (name (string-ascii 100))
                (description (string-ascii 500))
                (budget uint)
                (duration-months uint)
                (location (string-ascii 200))
                (project-type (string-ascii 50)))
  (let ((project-id (+ (var-get project-counter) u1)))
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> budget u0) ERR-INVALID-PARAMETERS)
    (asserts! (> duration-months u0) ERR-INVALID-PARAMETERS)
    
    (map-set projects project-id {
      name: name,
      description: description,
      owner: tx-sender,
      budget: budget,
      allocated-budget: u0,
      duration-months: duration-months,
      start-block: block-height,
      status: STATUS-PLANNING,
      progress-percentage: u0,
      created-at: block-height,
      updated-at: block-height,
      location: location,
      project-type: project-type
    })
    
    (map-set project-permissions 
      {project-id: project-id, user: tx-sender}
      {can-edit: true, can-view: true, can-approve: true, role: "owner"})
    
    (var-set project-counter project-id)
    (var-set total-projects (+ (var-get total-projects) u1))
    (ok project-id)
  )
)

;; Add a milestone to a project
(define-public (add-milestone 
                (project-id uint)
                (name (string-ascii 100))
                (description (string-ascii 300))
                (duration-months uint)
                (budget-allocation uint)
                (dependencies (list 10 uint)))
  (let (
    (milestone-id (+ (var-get milestone-counter) u1))
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (current-milestones (default-to (list) (map-get? project-milestones project-id)))
  )
    (asserts! (is-authorized project-id tx-sender "edit") ERR-UNAUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> duration-months u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= (+ (get allocated-budget project) budget-allocation) (get budget project)) ERR-INSUFFICIENT-FUNDS)
    
    (map-set milestones milestone-id {
      project-id: project-id,
      name: name,
      description: description,
      duration-months: duration-months,
      budget-allocation: budget-allocation,
      target-completion: (+ block-height (* duration-months u4320)), ;; Approximate blocks per month
      actual-completion: none,
      status: STATUS-PLANNING,
      progress-percentage: u0,
      dependencies: dependencies,
      created-at: block-height,
      updated-at: block-height
    })
    
    ;; Update project allocated budget
    (map-set projects project-id 
      (merge project {allocated-budget: (+ (get allocated-budget project) budget-allocation),
                      updated-at: block-height}))
    
    ;; Add milestone to project's milestone list
    (map-set project-milestones project-id 
      (unwrap! (as-max-len? (append current-milestones milestone-id) u20) ERR-INVALID-PARAMETERS))
    
    (var-set milestone-counter milestone-id)
    (ok milestone-id)
  )
)

;; Update milestone progress
(define-public (update-milestone-progress 
                (milestone-id uint)
                (progress-percentage uint)
                (status (string-ascii 20))
                (notes (string-ascii 200)))
  (let ((milestone (unwrap! (map-get? milestones milestone-id) ERR-MILESTONE-NOT-FOUND)))
    (asserts! (is-authorized (get project-id milestone) tx-sender "edit") ERR-UNAUTHORIZED)
    (asserts! (<= progress-percentage u100) ERR-INVALID-PERCENTAGE)
    (asserts! (is-valid-status status) ERR-INVALID-STATUS)
    
    (map-set milestones milestone-id 
      (merge milestone {
        progress-percentage: progress-percentage,
        status: status,
        updated-at: block-height,
        actual-completion: (if (is-eq status STATUS-COMPLETED) (some block-height) none)
      }))
    
    ;; Update project progress
    (try! (update-project-progress (get project-id milestone)))
    (ok true)
  )
)

;; Allocate resources to a project
(define-public (allocate-resources 
                (project-id uint)
                (resource-type (string-ascii 50))
                (amount uint)
                (notes (string-ascii 200)))
  (let ((project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND)))
    (asserts! (is-authorized project-id tx-sender "edit") ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len resource-type) u0) ERR-INVALID-PARAMETERS)
    
    (map-set resource-allocations 
      {project-id: project-id, resource-type: resource-type}
      {
        allocated-amount: amount,
        used-amount: u0,
        allocation-date: block-height,
        notes: notes
      })
    (ok true)
  )
)

;; Update project status
(define-public (update-project-status 
                (project-id uint)
                (new-status (string-ascii 20)))
  (let ((project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND)))
    (asserts! (is-authorized project-id tx-sender "edit") ERR-UNAUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    
    (map-set projects project-id 
      (merge project {status: new-status, updated-at: block-height}))
    (ok true)
  )
)

;; Grant project permissions
(define-public (grant-project-permission 
                (project-id uint)
                (user principal)
                (can-edit bool)
                (can-view bool)
                (can-approve bool)
                (role (string-ascii 30)))
  (let ((project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND)))
    (asserts! (is-authorized project-id tx-sender "approve") ERR-UNAUTHORIZED)
    
    (map-set project-permissions 
      {project-id: project-id, user: user}
      {can-edit: can-edit, can-view: can-view, can-approve: can-approve, role: role})
    (ok true)
  )
)

;; Emergency pause contract (owner only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

;; read only functions

;; Get project details
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

;; Get milestone details
(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

;; Get project milestones
(define-read-only (get-project-milestones (project-id uint))
  (map-get? project-milestones project-id)
)

;; Get resource allocation
(define-read-only (get-resource-allocation (project-id uint) (resource-type (string-ascii 50)))
  (map-get? resource-allocations {project-id: project-id, resource-type: resource-type})
)

;; Get project metrics
(define-read-only (get-project-metrics (project-id uint))
  (map-get? project-metrics project-id)
)

;; Get user permissions for project
(define-read-only (get-user-permissions (project-id uint) (user principal))
  (map-get? project-permissions {project-id: project-id, user: user})
)

;; Calculate project efficiency score
(define-read-only (calculate-project-efficiency (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (budget-efficiency (if (> (get allocated-budget project) u0) 
                        (/ (* (get allocated-budget project) u100) (get budget project)) 
                        u0))
    (progress-score (get progress-percentage project))
    (time-efficiency (calculate-time-efficiency project-id))
  )
    (ok (/ (+ budget-efficiency progress-score time-efficiency) u3))
  )
)

;; Get total number of projects
(define-read-only (get-total-projects)
  (var-get total-projects)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-projects: (var-get total-projects),
    total-milestones: (var-get milestone-counter),
    contract-paused: (var-get contract-paused)
  }
)

;; private functions

;; Check if user is authorized for project action
(define-private (is-authorized (project-id uint) (user principal) (action (string-ascii 10)))
  (let (
    (project (unwrap! (map-get? projects project-id) false))
    (permissions (map-get? project-permissions {project-id: project-id, user: user}))
  )
    (if (is-eq user (get owner project))
      true
      (match permissions
        perms (if (is-eq action "edit")
                (get can-edit perms)
                (if (is-eq action "view")
                  (get can-view perms)
                  (if (is-eq action "approve")
                    (get can-approve perms)
                    false)))
        false
      )
    )
  )
)

;; Validate status string
(define-private (is-valid-status (status (string-ascii 20)))
  (or 
    (is-eq status STATUS-PLANNING)
    (is-eq status STATUS-ACTIVE)
    (is-eq status STATUS-ON-HOLD)
    (is-eq status STATUS-COMPLETED)
    (is-eq status STATUS-CANCELLED)
  )
)

;; Update project overall progress based on milestones
(define-private (update-project-progress (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (milestone-list (default-to (list) (map-get? project-milestones project-id)))
    (total-progress (calculate-overall-progress milestone-list))
  )
    (map-set projects project-id 
      (merge project {progress-percentage: total-progress, updated-at: block-height}))
    (ok true)
  )
)

;; Calculate overall progress from milestone list
(define-private (calculate-overall-progress (milestone-list (list 20 uint)))
  (fold calculate-milestone-progress milestone-list u0)
)

;; Calculate progress contribution from individual milestone
(define-private (calculate-milestone-progress (milestone-id uint) (acc uint))
  (let ((milestone (map-get? milestones milestone-id)))
    (match milestone
      m (+ acc (get progress-percentage m))
      acc
    )
  )
)

;; Calculate time efficiency for a project
(define-private (calculate-time-efficiency (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) u0))
    (expected-duration (* (get duration-months project) u4320))
    (actual-duration (- block-height (get start-block project)))
  )
    (if (<= actual-duration expected-duration)
      u100
      (if (> actual-duration u0)
        (/ (* expected-duration u100) actual-duration)
        u0
      )
    )
  )
)

