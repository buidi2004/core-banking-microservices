# eKYC AI production-readiness report

**Assessment date:** 2026-11-27  
**Release decision:** **BLOCKED — not ready for production banking traffic**

This report separates measured results from missing evidence. Passing unit tests and a successful local sample run do not establish production biometric accuracy, legal authority, or regulatory certification.

## Changes made in this assessment

- `/metrics` now requires the gateway shared key when gateway authentication is enabled. Its telemetry no longer retains or returns mean face-match or liveness scores.
- eKYC request logs no longer emit user ID, session ID, similarity, or liveness score. Identity biometric logs no longer emit those identifiers or scores either.
- The gateway no longer has a predictable default internal key. With gateway authentication enabled, eKYC startup fails if either the gateway key or proof-signing key is shorter than 32 characters.
- Replaced a three-failure, 15-minute account lock with per-user exponential cooldown from 1 to 30 seconds and HTTP 429 `Retry-After`. This reduces account-lock denial-of-service risk, but does not replace gateway/device/IP abuse controls or step-up authentication.
- Added model asset provenance and a production license gate in [MODEL_PROVENANCE.md](MODEL_PROVENANCE.md).

## Accuracy and data evidence

An exploratory evaluation used publicly available AxonData selfie and official-ID samples. It is not an approved DG2 chip dataset and must not be treated as representative of Vietnamese eKYC traffic.

| Measure | Result | Interpretation |
| --- | ---: | --- |
| Subjects / genuine pairs | 30 / 480 | Small sample; no demographic or device subgroup has enough power for production claims. |
| Random impostor pairs / unique subject dyads | 13,788 / 435 | Pairs share people, so the nominal pair count is not an independent sample size. |
| False accepts at threshold 0.42 | 0 | Pair-independent exact one-sided 95% FAR upper bound is 2.17×10⁻⁴, above the proposed 1×10⁻⁵ target. This is only a diagnostic because of pair dependence. |
| False rejects at threshold 0.42 | 33/480 = 6.875% | Above the proposed 2% overall FRR target. |
| Threshold 0.32 sample FRR | 6/480 = 1.25% | Same exploratory set was swept; this is not a holdout result and cannot set the production threshold. |
| Hard impostors / twins / siblings | Not measured | The sample does not provide an appropriately labeled hard-impostor test set. |
| PAD APCER / BPCER | Not measured | No PAD attack dataset with verified permission for this use was evaluated. |

Do not interpret 13,788 cross-person comparisons as 13,788 independent observations. The report keeps the effective sample size unknown and does not treat zero observed false accepts as proof that FAR meets the target.

## Runtime performance evidence

Measurements were CPU-only, one image at a time, with no production concurrency. CUDA could not initialize because required CUDA/cuDNN libraries were unavailable.

| Operation | p50 | p95 | p99 |
| --- | ---: | ---: | ---: |
| Face detection | 115.0 ms | 130.5 ms | 136.8 ms |
| ArcFace embedding | 81.6 ms | 92.5 ms | 97.0 ms |
| Single-frame liveness | 82.9 ms | 90.9 ms | 97.0 ms |
| Active liveness, single-image timing probe | 217.1 ms | 272.7 ms | 287.9 ms |
| Selfie + three repeated auxiliary frames, sequential | 899.8 ms | 1,007.2 ms | 1,078.3 ms |
| Selfie + three repeated auxiliary frames, batched | 882.8 ms | 981.7 ms | 1,111.5 ms |

The auxiliary-frame timing probe repeats the same frame and is not a realistic capture sequence. No GPU, multi-request load, API end-to-end, network/crypto, or timeout-rate measurement is available. The proposed server p95 250 ms and end-to-end p95 1.5 s gates therefore remain unproven.

## Product and security release blockers

1. **Model rights:** `w600k_r50.onnx` has the same SHA-256 as the `buffalo_l` recognition model. InsightFace says public pretrained model assets are for non-commercial research only. The exact detector file also has no complete license chain recorded in this repository. Obtain written commercial rights or replace these weights with cleared models before commercial evaluation/deployment. [InsightFace model policy](https://github.com/deepinsight/insightface/blob/master/python-package/docs/model_zoo.md), [matching recognition model digest](https://huggingface.co/immich-app/buffalo_l/blob/main/recognition/model.onnx).
2. **Approved data:** secure a lawful, consented DG2/selfie holdout and labeled PAD attack set. PAD datasets such as CASIA-SURF CeFA require a signed licensing agreement, with commercial licensing handled separately. [CASIA-SURF CeFA access terms](https://sites.google.com/view/face-anti-spoofing-challenge/dataset-download/casia-surf-cefacvpr2020).
3. **Biometric proof binding:** the proof is one-time by session ID in Identity Service, but does not carry a device binding or a distinct `jti`. Add trusted server-verified device context and step-up policy, then test replay across device/session/purpose boundaries.
4. **Abuse controls:** the new per-user cooldown is bounded, but device/IP/gateway rate controls and an approved step-up flow remain necessary. A caller able to trigger failed checks against a known account can still cause short cooldowns.
5. **Production performance:** run CUDA on the actual target GPU and benchmark the complete deployed API under defined concurrency, realistic frame sequences, network conditions, and timeout criteria.
6. **Regulatory/product approval:** Legal and the biometric risk owner must approve current Vietnamese legal requirements, thresholds, retention, consent, manual-review policy, PAD certification requirements, and customer impact before release.

## Independent face-verification evaluation

NIST FRTE 1:1 is a practical independent benchmark route that avoids obtaining NIST's face images directly: NIST receives a validated, encrypted implementation and evaluates it on its own collections. Participation is free, requires a signed organizational agreement and a C++ API implementation, and publishes results attributed to the submitting organization. It evaluates face verification, not DG2-specific matching, PAD, or the complete eKYC flow. [NIST participation guide](https://pages.nist.gov/frvt/html/frvt11.html), [FRTE 1:1 API](https://pages.nist.gov/frvt/api/FRVT_ongoing_11_api.pdf).

## Verification performed

- 6 production-hardening tests passed.
- 3 benchmark confidence/reporting tests passed.
- 19 existing eKYC route, image-quality, session, and crypto tests passed.
- `py_compile` and `git diff --check` passed for the changed Python files.

**Release gate:** keep the service out of production until blockers 1–6 are closed or explicitly accepted by the responsible legal, security, and biometric risk owners with documented evidence.
