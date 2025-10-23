;; Weather Platform for Agricultural Meteorology
;; Manages localized forecasting, climate analysis, risk assessment, and advisory services

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-data (err u103))

(define-data-var forecast-nonce uint u0)
(define-data-var advisory-nonce uint u0)

(define-map forecasts
  { forecast-id: uint }
  {
    provider: principal,
    location-code: (string-ascii 20),
    forecast-data-hash: (string-ascii 64),
    timestamp: uint,
    validity-period: uint,
    confidence-level: uint
  }
)

(define-map climate-analyses
  { location-code: (string-ascii 20), analysis-period: uint }
  {
    analyst: principal,
    data-hash: (string-ascii 64),
    risk-score: uint,
    created-at: uint
  }
)

(define-map advisories
  { advisory-id: uint }
  {
    issuer: principal,
    location-code: (string-ascii 20),
    advisory-type: (string-ascii 30),
    severity: uint,
    message-hash: (string-ascii 64),
    issued-at: uint,
    active: bool
  }
)

(define-map service-providers
  { provider: principal }
  { verified: bool, rating: uint, forecasts-issued: uint }
)

(define-public (register-provider)
  (ok (map-set service-providers
    { provider: tx-sender }
    { verified: false, rating: u50, forecasts-issued: u0 }
  ))
)

(define-public (verify-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (provider-data (unwrap! (map-get? service-providers { provider: provider }) err-not-found))
      )
      (ok (map-set service-providers
        { provider: provider }
        (merge provider-data { verified: true })
      ))
    )
  )
)

(define-public (submit-forecast 
  (location-code (string-ascii 20))
  (forecast-data-hash (string-ascii 64))
  (validity-period uint)
  (confidence-level uint))
  (let
    (
      (forecast-id (var-get forecast-nonce))
      (provider-data (unwrap! (map-get? service-providers { provider: tx-sender }) err-unauthorized))
    )
    (asserts! (get verified provider-data) err-unauthorized)
    (asserts! (<= confidence-level u100) err-invalid-data)
    (map-set forecasts
      { forecast-id: forecast-id }
      {
        provider: tx-sender,
        location-code: location-code,
        forecast-data-hash: forecast-data-hash,
        timestamp: stacks-block-height,
        validity-period: validity-period,
        confidence-level: confidence-level
      }
    )
    (map-set service-providers
      { provider: tx-sender }
      (merge provider-data { forecasts-issued: (+ (get forecasts-issued provider-data) u1) })
    )
    (var-set forecast-nonce (+ forecast-id u1))
    (ok forecast-id)
  )
)

(define-public (submit-climate-analysis
  (location-code (string-ascii 20))
  (analysis-period uint)
  (data-hash (string-ascii 64))
  (risk-score uint))
  (begin
    (asserts! (<= risk-score u100) err-invalid-data)
    (ok (map-set climate-analyses
      { location-code: location-code, analysis-period: analysis-period }
      {
        analyst: tx-sender,
        data-hash: data-hash,
        risk-score: risk-score,
        created-at: stacks-block-height
      }
    ))
  )
)

(define-public (issue-advisory
  (location-code (string-ascii 20))
  (advisory-type (string-ascii 30))
  (severity uint)
  (message-hash (string-ascii 64)))
  (let
    (
      (advisory-id (var-get advisory-nonce))
      (provider-data (unwrap! (map-get? service-providers { provider: tx-sender }) err-unauthorized))
    )
    (asserts! (get verified provider-data) err-unauthorized)
    (asserts! (<= severity u5) err-invalid-data)
    (map-set advisories
      { advisory-id: advisory-id }
      {
        issuer: tx-sender,
        location-code: location-code,
        advisory-type: advisory-type,
        severity: severity,
        message-hash: message-hash,
        issued-at: stacks-block-height,
        active: true
      }
    )
    (var-set advisory-nonce (+ advisory-id u1))
    (ok advisory-id)
  )
)

(define-public (deactivate-advisory (advisory-id uint))
  (let
    (
      (advisory (unwrap! (map-get? advisories { advisory-id: advisory-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get issuer advisory)) err-unauthorized)
    (ok (map-set advisories
      { advisory-id: advisory-id }
      (merge advisory { active: false })
    ))
  )
)

(define-read-only (get-forecast (forecast-id uint))
  (ok (map-get? forecasts { forecast-id: forecast-id }))
)

(define-read-only (get-climate-analysis (location-code (string-ascii 20)) (analysis-period uint))
  (ok (map-get? climate-analyses { location-code: location-code, analysis-period: analysis-period }))
)

(define-read-only (get-advisory (advisory-id uint))
  (ok (map-get? advisories { advisory-id: advisory-id }))
)

(define-read-only (get-provider-info (provider principal))
  (ok (map-get? service-providers { provider: provider }))
)
