;; Emergency Communication Hub Contract
;; Manages resilient community communication networks and emergency broadcasting systems

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-severity (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-expired (err u106))

;; Alert severity levels
(define-constant severity-info u1)
(define-constant severity-warning u2)
(define-constant severity-critical u3)
(define-constant severity-emergency u4)

;; Status types
(define-constant status-safe u1)
(define-constant status-needs-help u2)
(define-constant status-evacuating u3)
(define-constant status-sheltered u4)

;; Data Variables
(define-data-var alert-nonce uint u0)
(define-data-var resource-nonce uint u0)
(define-data-var channel-nonce uint u0)
(define-data-var training-nonce uint u0)
(define-data-var equipment-nonce uint u0)

;; Data Maps

;; Emergency alerts storage
(define-map emergency-alerts
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        message: (string-ascii 500),
        severity: uint,
        location: (string-ascii 100),
        created-at: uint,
        expires-at: uint,
        active: bool
    }
)

;; Communication channels
(define-map communication-channels
    uint
    {
        name: (string-ascii 50),
        coordinator: principal,
        region: (string-ascii 100),
        created-at: uint,
        active: bool,
        subscriber-count: uint
    }
)

;; Channel subscriptions
(define-map channel-subscriptions
    { channel-id: uint, subscriber: principal }
    { subscribed-at: uint, active: bool }
)

;; Community status reports
(define-map status-reports
    principal
    {
        status: uint,
        location: (string-ascii 100),
        message: (string-ascii 200),
        reported-at: uint,
        needs-assistance: bool
    }
)

;; Emergency resources
(define-map emergency-resources
    uint
    {
        resource-type: (string-ascii 50),
        quantity: uint,
        location: (string-ascii 100),
        provider: principal,
        available: bool,
        created-at: uint
    }
)

;; Training programs
(define-map training-programs
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 300),
        instructor: principal,
        capacity: uint,
        enrolled: uint,
        scheduled-at: uint,
        completed: bool
    }
)

;; Training certifications
(define-map training-certifications
    { training-id: uint, participant: principal }
    { completed-at: uint, valid-until: uint, certified: bool }
)

;; Emergency equipment registry
(define-map equipment-registry
    uint
    {
        equipment-type: (string-ascii 50),
        owner: principal,
        location: (string-ascii 100),
        available: bool,
        last-check: uint
    }
)

;; Authorized responders
(define-map authorized-responders
    principal
    { authorized: bool, role: (string-ascii 50), authorized-at: uint }
)

;; Read-only functions

(define-read-only (get-alert (alert-id uint))
    (map-get? emergency-alerts alert-id)
)

(define-read-only (get-channel (channel-id uint))
    (map-get? communication-channels channel-id)
)

(define-read-only (get-subscription (channel-id uint) (subscriber principal))
    (map-get? channel-subscriptions { channel-id: channel-id, subscriber: subscriber })
)

(define-read-only (get-status-report (user principal))
    (map-get? status-reports user)
)

(define-read-only (get-resource (resource-id uint))
    (map-get? emergency-resources resource-id)
)

(define-read-only (get-training (training-id uint))
    (map-get? training-programs training-id)
)

(define-read-only (get-certification (training-id uint) (participant principal))
    (map-get? training-certifications { training-id: training-id, participant: participant })
)

(define-read-only (get-equipment (equipment-id uint))
    (map-get? equipment-registry equipment-id)
)

(define-read-only (is-authorized-responder (responder principal))
    (default-to false (get authorized (map-get? authorized-responders responder)))
)

(define-read-only (get-alert-nonce)
    (var-get alert-nonce)
)

(define-read-only (get-channel-nonce)
    (var-get channel-nonce)
)

(define-read-only (get-resource-nonce)
    (var-get resource-nonce)
)

;; Public functions

;; Create emergency alert
(define-public (create-alert (title (string-ascii 100)) (message (string-ascii 500)) 
                             (severity uint) (location (string-ascii 100)) (duration uint))
    (let
        (
            (alert-id (+ (var-get alert-nonce) u1))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-responder tx-sender)) err-unauthorized)
        (asserts! (and (>= severity severity-info) (<= severity severity-emergency)) err-invalid-severity)
        (map-set emergency-alerts alert-id
            {
                creator: tx-sender,
                title: title,
                message: message,
                severity: severity,
                location: location,
                created-at: stacks-block-height,
                expires-at: (+ stacks-block-height duration),
                active: true
            }
        )
        (var-set alert-nonce alert-id)
        (ok alert-id)
    )
)

;; Deactivate alert
(define-public (deactivate-alert (alert-id uint))
    (let
        (
            (alert (unwrap! (map-get? emergency-alerts alert-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get creator alert)) (is-eq tx-sender contract-owner)) err-unauthorized)
        (map-set emergency-alerts alert-id (merge alert { active: false }))
        (ok true)
    )
)

;; Create communication channel
(define-public (create-channel (name (string-ascii 50)) (region (string-ascii 100)))
    (let
        (
            (channel-id (+ (var-get channel-nonce) u1))
        )
        (map-set communication-channels channel-id
            {
                name: name,
                coordinator: tx-sender,
                region: region,
                created-at: stacks-block-height,
                active: true,
                subscriber-count: u0
            }
        )
        (var-set channel-nonce channel-id)
        (ok channel-id)
    )
)

;; Subscribe to channel
(define-public (subscribe-to-channel (channel-id uint))
    (let
        (
            (channel (unwrap! (map-get? communication-channels channel-id) err-not-found))
            (existing-sub (map-get? channel-subscriptions { channel-id: channel-id, subscriber: tx-sender }))
        )
        (asserts! (get active channel) err-not-found)
        (asserts! (is-none existing-sub) err-already-exists)
        (map-set channel-subscriptions { channel-id: channel-id, subscriber: tx-sender }
            { subscribed-at: stacks-block-height, active: true }
        )
        (map-set communication-channels channel-id 
            (merge channel { subscriber-count: (+ (get subscriber-count channel) u1) })
        )
        (ok true)
    )
)

;; Unsubscribe from channel
(define-public (unsubscribe-from-channel (channel-id uint))
    (let
        (
            (channel (unwrap! (map-get? communication-channels channel-id) err-not-found))
            (subscription (unwrap! (map-get? channel-subscriptions { channel-id: channel-id, subscriber: tx-sender }) err-not-found))
        )
        (map-set channel-subscriptions { channel-id: channel-id, subscriber: tx-sender }
            (merge subscription { active: false })
        )
        (map-set communication-channels channel-id 
            (merge channel { subscriber-count: (- (get subscriber-count channel) u1) })
        )
        (ok true)
    )
)

;; Report status
(define-public (report-status (status uint) (location (string-ascii 100)) 
                              (message (string-ascii 200)) (needs-assistance bool))
    (begin
        (asserts! (and (>= status status-safe) (<= status status-sheltered)) err-invalid-status)
        (map-set status-reports tx-sender
            {
                status: status,
                location: location,
                message: message,
                reported-at: stacks-block-height,
                needs-assistance: needs-assistance
            }
        )
        (ok true)
    )
)

;; Register emergency resource
(define-public (register-resource (resource-type (string-ascii 50)) (quantity uint) (location (string-ascii 100)))
    (let
        (
            (resource-id (+ (var-get resource-nonce) u1))
        )
        (map-set emergency-resources resource-id
            {
                resource-type: resource-type,
                quantity: quantity,
                location: location,
                provider: tx-sender,
                available: true,
                created-at: stacks-block-height
            }
        )
        (var-set resource-nonce resource-id)
        (ok resource-id)
    )
)

;; Update resource availability
(define-public (update-resource-availability (resource-id uint) (available bool))
    (let
        (
            (resource (unwrap! (map-get? emergency-resources resource-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get provider resource)) err-unauthorized)
        (map-set emergency-resources resource-id (merge resource { available: available }))
        (ok true)
    )
)

;; Create training program
(define-public (create-training (title (string-ascii 100)) (description (string-ascii 300)) 
                                (capacity uint) (scheduled-at uint))
    (let
        (
            (training-id (+ (var-get training-nonce) u1))
        )
        (asserts! (is-authorized-responder tx-sender) err-unauthorized)
        (map-set training-programs training-id
            {
                title: title,
                description: description,
                instructor: tx-sender,
                capacity: capacity,
                enrolled: u0,
                scheduled-at: scheduled-at,
                completed: false
            }
        )
        (var-set training-nonce training-id)
        (ok training-id)
    )
)

;; Enroll in training
(define-public (enroll-training (training-id uint))
    (let
        (
            (training (unwrap! (map-get? training-programs training-id) err-not-found))
            (existing-cert (map-get? training-certifications { training-id: training-id, participant: tx-sender }))
        )
        (asserts! (is-none existing-cert) err-already-exists)
        (asserts! (< (get enrolled training) (get capacity training)) err-unauthorized)
        (map-set training-programs training-id
            (merge training { enrolled: (+ (get enrolled training) u1) })
        )
        (map-set training-certifications { training-id: training-id, participant: tx-sender }
            { completed-at: u0, valid-until: u0, certified: false }
        )
        (ok true)
    )
)

;; Complete training and certify
(define-public (certify-participant (training-id uint) (participant principal) (validity-period uint))
    (let
        (
            (training (unwrap! (map-get? training-programs training-id) err-not-found))
            (certification (unwrap! (map-get? training-certifications { training-id: training-id, participant: participant }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get instructor training)) err-unauthorized)
        (map-set training-certifications { training-id: training-id, participant: participant }
            {
                completed-at: stacks-block-height,
                valid-until: (+ stacks-block-height validity-period),
                certified: true
            }
        )
        (ok true)
    )
)

;; Register equipment
(define-public (register-equipment (equipment-type (string-ascii 50)) (location (string-ascii 100)))
    (let
        (
            (equipment-id (+ (var-get equipment-nonce) u1))
        )
        (map-set equipment-registry equipment-id
            {
                equipment-type: equipment-type,
                owner: tx-sender,
                location: location,
                available: true,
                last-check: stacks-block-height
            }
        )
        (var-set equipment-nonce equipment-id)
        (ok equipment-id)
    )
)

;; Update equipment status
(define-public (update-equipment-status (equipment-id uint) (available bool))
    (let
        (
            (equipment (unwrap! (map-get? equipment-registry equipment-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner equipment)) err-unauthorized)
        (map-set equipment-registry equipment-id 
            (merge equipment { available: available, last-check: stacks-block-height })
        )
        (ok true)
    )
)

;; Authorize responder (owner only)
(define-public (authorize-responder (responder principal) (role (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-responders responder
            { authorized: true, role: role, authorized-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Revoke responder authorization (owner only)
(define-public (revoke-responder (responder principal))
    (let
        (
            (responder-data (unwrap! (map-get? authorized-responders responder) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-responders responder (merge responder-data { authorized: false }))
        (ok true)
    )
)

;; title: emergency-communication-hub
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

