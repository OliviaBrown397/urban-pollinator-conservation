;; Pollinator Conservation Hub
;; A decentralized platform for urban pollinator habitat management and conservation coordination

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_HABITAT_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_COLONY_NOT_FOUND (err u103))
(define-constant ERR_PROJECT_NOT_FOUND (err u104))
(define-constant ERR_PROGRAM_NOT_FOUND (err u105))
(define-constant ERR_OBSERVATION_NOT_FOUND (err u106))
(define-constant ERR_INVALID_HEALTH_SCORE (err u107))

;; Data Variables
(define-data-var total-habitats uint u0)
(define-data-var total-colonies uint u0)
(define-data-var total-projects uint u0)
(define-data-var total-observations uint u0)
(define-data-var total-programs uint u0)
(define-data-var total-volunteers uint u0)

;; Data Maps
(define-map habitat-registry uint {
    location: (string-ascii 100),
    area-sqm: uint,
    plant-species: (string-ascii 200),
    created-by: principal,
    created-at: uint,
    quality-score: uint,
    active: bool,
    last-maintained: uint
})

(define-map bee-colonies uint {
    habitat-id: uint,
    species: (string-ascii 50),
    estimated-population: uint,
    health-status: (string-ascii 20),
    health-score: uint,
    monitored-by: principal,
    last-inspection: uint,
    hive-type: (string-ascii 30)
})

(define-map pollinator-observations uint {
    habitat-id: uint,
    observer: principal,
    species-observed: (string-ascii 50),
    count: uint,
    timestamp: uint,
    notes: (string-ascii 200),
    verified: bool
})

(define-map conservation-projects uint {
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-area-sqm: uint,
    current-area-sqm: uint,
    coordinator: principal,
    start-date: uint,
    volunteer-hours: uint,
    completed: bool,
    funding-received: uint
})

(define-map education-programs uint {
    title: (string-ascii 100),
    description: (string-ascii 300),
    instructor: principal,
    capacity: uint,
    enrolled: uint,
    start-date: uint,
    program-type: (string-ascii 30),
    active: bool
})

(define-map volunteer-registry principal {
    hours-contributed: uint,
    projects-joined: uint,
    observations-made: uint,
    joined-at: uint,
    skill-level: (string-ascii 20)
})

(define-map project-volunteers {project-id: uint, volunteer: principal} uint)
(define-map program-enrollments {program-id: uint, participant: principal} bool)

;; Read-only functions
(define-read-only (get-habitat (habitat-id uint))
    (map-get? habitat-registry habitat-id)
)

(define-read-only (get-colony (colony-id uint))
    (map-get? bee-colonies colony-id)
)

(define-read-only (get-observation (obs-id uint))
    (map-get? pollinator-observations obs-id)
)

(define-read-only (get-project (project-id uint))
    (map-get? conservation-projects project-id)
)

(define-read-only (get-program (program-id uint))
    (map-get? education-programs program-id)
)

(define-read-only (get-volunteer-info (volunteer principal))
    (map-get? volunteer-registry volunteer)
)

(define-read-only (get-total-habitats)
    (var-get total-habitats)
)

(define-read-only (get-total-colonies)
    (var-get total-colonies)
)

(define-read-only (get-total-observations)
    (var-get total-observations)
)

(define-read-only (get-volunteer-count)
    (var-get total-volunteers)
)

(define-read-only (is-enrolled (program-id uint) (participant principal))
    (default-to false (map-get? program-enrollments {program-id: program-id, participant: participant}))
)

;; Public functions

;; Register a new pollinator habitat
(define-public (register-habitat
    (location (string-ascii 100))
    (area-sqm uint)
    (plant-species (string-ascii 200))
    (quality-score uint))
    (begin
        (asserts! (> area-sqm u0) ERR_INVALID_DATA)
        (asserts! (<= quality-score u100) ERR_INVALID_HEALTH_SCORE)
        (let ((habitat-id (+ (var-get total-habitats) u1)))
            (map-set habitat-registry habitat-id {
                location: location,
                area-sqm: area-sqm,
                plant-species: plant-species,
                created-by: tx-sender,
                created-at: stacks-block-height,
                quality-score: quality-score,
                active: true,
                last-maintained: stacks-block-height
            })
            (var-set total-habitats habitat-id)
            (register-volunteer-if-new)
            (ok habitat-id)
        )
    )
)

;; Record a bee colony
(define-public (record-colony
    (habitat-id uint)
    (species (string-ascii 50))
    (estimated-population uint)
    (health-status (string-ascii 20))
    (health-score uint)
    (hive-type (string-ascii 30)))
    (begin
        (asserts! (is-some (map-get? habitat-registry habitat-id)) ERR_HABITAT_NOT_FOUND)
        (asserts! (<= health-score u100) ERR_INVALID_HEALTH_SCORE)
        (let ((colony-id (+ (var-get total-colonies) u1)))
            (map-set bee-colonies colony-id {
                habitat-id: habitat-id,
                species: species,
                estimated-population: estimated-population,
                health-status: health-status,
                health-score: health-score,
                monitored-by: tx-sender,
                last-inspection: stacks-block-height,
                hive-type: hive-type
            })
            (var-set total-colonies colony-id)
            (register-volunteer-if-new)
            (ok colony-id)
        )
    )
)

;; Submit pollinator observation
(define-public (submit-observation
    (habitat-id uint)
    (species-observed (string-ascii 50))
    (count uint)
    (notes (string-ascii 200)))
    (begin
        (asserts! (is-some (map-get? habitat-registry habitat-id)) ERR_HABITAT_NOT_FOUND)
        (let (
            (obs-id (+ (var-get total-observations) u1))
            (volunteer-data (default-to 
                {hours-contributed: u0, projects-joined: u0, observations-made: u0, joined-at: stacks-block-height, skill-level: "beginner"}
                (map-get? volunteer-registry tx-sender)
            ))
        )
            (map-set pollinator-observations obs-id {
                habitat-id: habitat-id,
                observer: tx-sender,
                species-observed: species-observed,
                count: count,
                timestamp: stacks-block-height,
                notes: notes,
                verified: false
            })
            (var-set total-observations obs-id)
            
            ;; Update volunteer stats
            (map-set volunteer-registry tx-sender (merge volunteer-data {
                observations-made: (+ (get observations-made volunteer-data) u1)
            }))
            (register-volunteer-if-new)
            (ok obs-id)
        )
    )
)

;; Create conservation project
(define-public (create-project
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target-area-sqm uint))
    (begin
        (asserts! (> target-area-sqm u0) ERR_INVALID_DATA)
        (let ((project-id (+ (var-get total-projects) u1)))
            (map-set conservation-projects project-id {
                title: title,
                description: description,
                target-area-sqm: target-area-sqm,
                current-area-sqm: u0,
                coordinator: tx-sender,
                start-date: stacks-block-height,
                volunteer-hours: u0,
                completed: false,
                funding-received: u0
            })
            (var-set total-projects project-id)
            (ok project-id)
        )
    )
)

;; Volunteer for project
(define-public (join-project (project-id uint) (hours-to-contribute uint))
    (let (
        (project (unwrap! (map-get? conservation-projects project-id) ERR_PROJECT_NOT_FOUND))
        (volunteer-data (default-to
            {hours-contributed: u0, projects-joined: u0, observations-made: u0, joined-at: stacks-block-height, skill-level: "beginner"}
            (map-get? volunteer-registry tx-sender)
        ))
        (current-hours (default-to u0 (map-get? project-volunteers {project-id: project-id, volunteer: tx-sender})))
    )
        (asserts! (not (get completed project)) ERR_PROJECT_NOT_FOUND)
        
        ;; Update project
        (map-set conservation-projects project-id (merge project {
            volunteer-hours: (+ (get volunteer-hours project) hours-to-contribute)
        }))
        
        ;; Update volunteer project hours
        (map-set project-volunteers {project-id: project-id, volunteer: tx-sender}
            (+ current-hours hours-to-contribute)
        )
        
        ;; Update volunteer registry
        (map-set volunteer-registry tx-sender (merge volunteer-data {
            hours-contributed: (+ (get hours-contributed volunteer-data) hours-to-contribute),
            projects-joined: (if (is-eq current-hours u0) 
                (+ (get projects-joined volunteer-data) u1)
                (get projects-joined volunteer-data)
            )
        }))
        (register-volunteer-if-new)
        (ok true)
    )
)

;; Create education program
(define-public (create-education-program
    (title (string-ascii 100))
    (description (string-ascii 300))
    (capacity uint)
    (program-type (string-ascii 30)))
    (begin
        (asserts! (> capacity u0) ERR_INVALID_DATA)
        (let ((program-id (+ (var-get total-programs) u1)))
            (map-set education-programs program-id {
                title: title,
                description: description,
                instructor: tx-sender,
                capacity: capacity,
                enrolled: u0,
                start-date: stacks-block-height,
                program-type: program-type,
                active: true
            })
            (var-set total-programs program-id)
            (ok program-id)
        )
    )
)

;; Enroll in education program
(define-public (enroll-in-program (program-id uint))
    (let ((program (unwrap! (map-get? education-programs program-id) ERR_PROGRAM_NOT_FOUND)))
        (asserts! (get active program) ERR_PROGRAM_NOT_FOUND)
        (asserts! (< (get enrolled program) (get capacity program)) ERR_INVALID_DATA)
        (asserts! (not (is-enrolled program-id tx-sender)) ERR_INVALID_DATA)
        
        (map-set education-programs program-id (merge program {
            enrolled: (+ (get enrolled program) u1)
        }))
        
        (map-set program-enrollments {program-id: program-id, participant: tx-sender} true)
        (ok true)
    )
)

;; Update habitat maintenance
(define-public (update-habitat-maintenance (habitat-id uint) (quality-score uint))
    (let ((habitat (unwrap! (map-get? habitat-registry habitat-id) ERR_HABITAT_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get created-by habitat)) ERR_UNAUTHORIZED)
        (asserts! (<= quality-score u100) ERR_INVALID_HEALTH_SCORE)
        
        (map-set habitat-registry habitat-id (merge habitat {
            quality-score: quality-score,
            last-maintained: stacks-block-height
        }))
        (ok true)
    )
)

;; Update colony health
(define-public (update-colony-health (colony-id uint) (health-status (string-ascii 20)) (health-score uint))
    (let ((colony (unwrap! (map-get? bee-colonies colony-id) ERR_COLONY_NOT_FOUND)))
        (asserts! (<= health-score u100) ERR_INVALID_HEALTH_SCORE)
        
        (map-set bee-colonies colony-id (merge colony {
            health-status: health-status,
            health-score: health-score,
            last-inspection: stacks-block-height
        }))
        (ok true)
    )
)

;; Verify observation (admin only)
(define-public (verify-observation (obs-id uint))
    (let ((observation (unwrap! (map-get? pollinator-observations obs-id) ERR_OBSERVATION_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        (map-set pollinator-observations obs-id (merge observation {
            verified: true
        }))
        (ok true)
    )
)

;; Complete project
(define-public (complete-project (project-id uint) (final-area-sqm uint))
    (let ((project (unwrap! (map-get? conservation-projects project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get coordinator project)) ERR_UNAUTHORIZED)
        (asserts! (not (get completed project)) ERR_PROJECT_NOT_FOUND)
        
        (map-set conservation-projects project-id (merge project {
            current-area-sqm: final-area-sqm,
            completed: true
        }))
        (ok true)
    )
)

;; Private functions

(define-private (register-volunteer-if-new)
    (if (is-none (map-get? volunteer-registry tx-sender))
        (begin
            (map-set volunteer-registry tx-sender {
                hours-contributed: u0,
                projects-joined: u0,
                observations-made: u0,
                joined-at: stacks-block-height,
                skill-level: "beginner"
            })
            (var-set total-volunteers (+ (var-get total-volunteers) u1))
            true
        )
        true
    )
)

