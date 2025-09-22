;; Vanguard Intellectual Property Registry Smart Contract
;; Advanced blockchain-based intellectual property protection with time-based validation

;; Define error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1000))
(define-constant ERR-INVALID-SIGNATURE-LENGTH (err u1001))
(define-constant ERR-NULL-SIGNATURE-DETECTED (err u1002))
(define-constant ERR-SIGNATURE-ALREADY-CLAIMED (err u1003))
(define-constant ERR-ASSET-NOT-REGISTERED (err u1004))
(define-constant ERR-INVALID-ASSET-IDENTIFIER (err u1005))
(define-constant ERR-ASSET-ID-OUT-OF-BOUNDS (err u1006))
(define-constant ERR-ASSET-PROTECTION-EXPIRED (err u1007))
(define-constant ERR-INVALID-PROTECTION-PERIOD (err u1008))
(define-constant ERR-NO-PROTECTION-PERIOD-SET (err u1009))

;; Define the contract
(define-data-var registry-administrator principal tx-sender)

;; Define a map to store intellectual asset registrations
(define-map intellectual-asset-registry
  { asset-id: uint }
  { owner: principal, registration-block: uint, digital-signature: (buff 32), protection-expiry: (optional uint) }
)

;; Define a map to track claimed digital signatures
(define-map claimed-digital-signatures
  { digital-signature: (buff 32) }
  { asset-id: uint }
)

;; Define a counter for asset IDs
(define-data-var asset-identifier-counter uint u0)

;; Function to register new intellectual property asset
(define-public (register-intellectual-asset (asset-signature (buff 32)) (protection-period (optional uint)))
  (let
    (
      (new-asset-id (+ (var-get asset-identifier-counter) u1))
      (current-block-height block-height)
    )
    ;; Perform comprehensive input validation
    (asserts! (is-eq (len asset-signature) u32) ERR-INVALID-SIGNATURE-LENGTH)
    (asserts! (not (is-eq asset-signature 0x0000000000000000000000000000000000000000000000000000000000000000)) ERR-NULL-SIGNATURE-DETECTED)
    (asserts! (is-none (map-get? claimed-digital-signatures { digital-signature: asset-signature })) ERR-SIGNATURE-ALREADY-CLAIMED)
    ;; Check protection period validity
    (asserts! (match protection-period
                expiry-block (> expiry-block current-block-height)
                true
              )
              ERR-INVALID-PROTECTION-PERIOD)
    
    ;; Register the intellectual property asset
    (map-set intellectual-asset-registry
      { asset-id: new-asset-id }
      { owner: tx-sender, registration-block: current-block-height, digital-signature: asset-signature, protection-expiry: protection-period }
    )
    ;; Track the claimed digital signature
    (map-set claimed-digital-signatures
      { digital-signature: asset-signature }
      { asset-id: new-asset-id }
    )
    (var-set asset-identifier-counter new-asset-id)
    (ok new-asset-id)
  )
)

;; Function to check intellectual property asset ownership
(define-read-only (check-asset-ownership (asset-id uint))
  (let
    (
      (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
    )
    (if (is-some asset-registration)
      (let
        (
          (unwrapped-asset-data (unwrap-panic asset-registration))
          (current-block-height block-height)
        )
        (if (and
              (is-some (get protection-expiry unwrapped-asset-data))
              (>= current-block-height (unwrap-panic (get protection-expiry unwrapped-asset-data)))
            )
          ERR-ASSET-PROTECTION-EXPIRED
          (ok (get owner unwrapped-asset-data))
        )
      )
      ERR-ASSET-NOT-REGISTERED
    )
  )
)

;; Function to verify intellectual property asset signature
(define-read-only (verify-asset-signature (asset-id uint) (signature-to-verify (buff 32)))
  (let
    (
      (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
    )
    (if (is-some asset-registration)
      (let
        (
          (unwrapped-asset-data (unwrap-panic asset-registration))
          (current-block-height block-height)
        )
        (if (and
              (is-some (get protection-expiry unwrapped-asset-data))
              (>= current-block-height (unwrap-panic (get protection-expiry unwrapped-asset-data)))
            )
          ERR-ASSET-PROTECTION-EXPIRED
          (ok (is-eq (get digital-signature unwrapped-asset-data) signature-to-verify))
        )
      )
      ERR-ASSET-NOT-REGISTERED
    )
  )
)

;; Function to transfer intellectual property asset ownership
(define-public (transfer-asset-ownership (asset-id uint) (new-owner principal))
  (let
    (
      (current-asset-counter (var-get asset-identifier-counter))
    )
    ;; Perform input validation
    (asserts! (<= asset-id current-asset-counter) ERR-ASSET-ID-OUT-OF-BOUNDS)
    (asserts! (> asset-id u0) ERR-INVALID-ASSET-IDENTIFIER)
    
    (let
      (
        (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
      )
      (asserts! (is-some asset-registration) ERR-ASSET-NOT-REGISTERED)
      (let
        (
          (unwrapped-asset-data (unwrap-panic asset-registration))
          (current-block-height block-height)
        )
        (asserts! (is-eq tx-sender (get owner unwrapped-asset-data)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (or
                    (is-none (get protection-expiry unwrapped-asset-data))
                    (< current-block-height (unwrap-panic (get protection-expiry unwrapped-asset-data)))
                  )
                  ERR-ASSET-PROTECTION-EXPIRED
        )
        (map-set intellectual-asset-registry
          { asset-id: asset-id }
          (merge unwrapped-asset-data { owner: new-owner })
        )
        (ok true)
      )
    )
  )
)

;; Function to check if a digital signature is already claimed
(define-read-only (is-signature-claimed (asset-signature (buff 32)))
  (is-some (map-get? claimed-digital-signatures { digital-signature: asset-signature }))
)

;; Function to extend intellectual property asset protection period
(define-public (extend-asset-protection (asset-id uint) (new-protection-expiry uint))
  (let
    (
      (current-asset-counter (var-get asset-identifier-counter))
      (current-block-height block-height)
    )
    ;; Perform input validation
    (asserts! (<= asset-id current-asset-counter) ERR-ASSET-ID-OUT-OF-BOUNDS)
    (asserts! (> asset-id u0) ERR-INVALID-ASSET-IDENTIFIER)
    (asserts! (> new-protection-expiry current-block-height) ERR-INVALID-PROTECTION-PERIOD)

    (let
      (
        (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
      )
      (asserts! (is-some asset-registration) ERR-ASSET-NOT-REGISTERED)
      (let
        (
          (unwrapped-asset-data (unwrap-panic asset-registration))
        )
        (asserts! (is-eq tx-sender (get owner unwrapped-asset-data)) ERR-UNAUTHORIZED-ACCESS)
        (match (get protection-expiry unwrapped-asset-data)
          current-expiry (if (> new-protection-expiry current-expiry)
                             (begin
                               (map-set intellectual-asset-registry
                                 { asset-id: asset-id }
                                 (merge unwrapped-asset-data { protection-expiry: (some new-protection-expiry) })
                               )
                               (ok true)
                             )
                             ERR-INVALID-PROTECTION-PERIOD)
          (begin
            (map-set intellectual-asset-registry
              { asset-id: asset-id }
              (merge unwrapped-asset-data { protection-expiry: (some new-protection-expiry) })
            )
            (ok true)
          )
        )
      )
    )
  )
)

;; Function to update intellectual property asset metadata (digital signature)
(define-public (update-asset-metadata (asset-id uint) (new-signature (buff 32)))
  (let
    (
      (current-asset-counter (var-get asset-identifier-counter))
    )
    ;; Perform input validation
    (asserts! (<= asset-id current-asset-counter) ERR-ASSET-ID-OUT-OF-BOUNDS)
    (asserts! (> asset-id u0) ERR-INVALID-ASSET-IDENTIFIER)
    (asserts! (is-eq (len new-signature) u32) ERR-INVALID-SIGNATURE-LENGTH)
    (asserts! (not (is-eq new-signature 0x0000000000000000000000000000000000000000000000000000000000000000)) ERR-NULL-SIGNATURE-DETECTED)
    
    (let
      (
        (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
      )
      (asserts! (is-some asset-registration) ERR-ASSET-NOT-REGISTERED)
      (let
        (
          (unwrapped-asset-data (unwrap-panic asset-registration))
          (current-block-height block-height)
        )
        ;; Check if the caller is the current owner
        (asserts! (is-eq tx-sender (get owner unwrapped-asset-data)) ERR-UNAUTHORIZED-ACCESS)
        ;; Check if the asset protection has not expired
        (asserts! (or
                    (is-none (get protection-expiry unwrapped-asset-data))
                    (< current-block-height (unwrap-panic (get protection-expiry unwrapped-asset-data)))
                  )
                  ERR-ASSET-PROTECTION-EXPIRED
        )
        ;; Remove the old signature from claimed-digital-signatures
        (map-delete claimed-digital-signatures { digital-signature: (get digital-signature unwrapped-asset-data) })
        ;; Update the asset registration with the new signature
        (map-set intellectual-asset-registry
          { asset-id: asset-id }
          (merge unwrapped-asset-data { digital-signature: new-signature })
        )
        ;; Add the new signature to claimed-digital-signatures
        (map-set claimed-digital-signatures
          { digital-signature: new-signature }
          { asset-id: asset-id }
        )
        (ok true)
      )
    )
  )
)

;; Function to verify the current owner of a specific intellectual property asset ID
(define-read-only (verify-asset-owner (asset-id uint))
  (let
    (
      (current-asset-counter (var-get asset-identifier-counter))
    )
    ;; Perform input validation
    (asserts! (<= asset-id current-asset-counter) ERR-ASSET-ID-OUT-OF-BOUNDS)
    (asserts! (> asset-id u0) ERR-INVALID-ASSET-IDENTIFIER)
    
    (let
      (
        (asset-registration (map-get? intellectual-asset-registry { asset-id: asset-id }))
      )
      (if (is-some asset-registration)
        (let
          (
            (unwrapped-asset-data (unwrap-panic asset-registration))
            (current-block-height block-height)
          )
          (if (and
                (is-some (get protection-expiry unwrapped-asset-data))
                (>= current-block-height (unwrap-panic (get protection-expiry unwrapped-asset-data)))
              )
            ERR-ASSET-PROTECTION-EXPIRED
            (ok { owner: (get owner unwrapped-asset-data), protection-expiry: (get protection-expiry unwrapped-asset-data) })
          )
        )
        ERR-ASSET-NOT-REGISTERED
      )
    )
  )
)