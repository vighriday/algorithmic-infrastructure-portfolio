# Architecture & Empirical ML Systems Report

**Platforms covered:** Scrybe AI (production trading intelligence platform) and Project Maniac (research-grade quantitative ML engine)

**Author:** Hriday Vig
**Date:** April 2026
**Audience:** AI / ML engineering review

---

## 1. Executive Overview

This report outlines the **infrastructure, compound AI workflows, and empirical validation systems** underpinning two large-scale, production-adjacent platforms developed over the last 18 months:

- **Scrybe AI** — a multi-agent AI committee, MCP tool ecosystem, and data orchestration stack serving equity conviction signals for the Indian market (NSE).
- **Project Maniac** — a heterogeneous deep-learning ensemble (GRU / Mamba / TFT) with conformal uncertainty quantification, trained on two decades of point-in-time NSE data.

The emphasis here is on **engineering rigor, not alpha**. This document deliberately excludes:

- Predictive feature weights, alpha generation formulas, proprietary thresholds
- Entry/exit logic, position-sizing coefficients, regime conviction tables
- Any numeric parameter whose disclosure would leak model edge

What *is* documented: the systems engineering, data-integrity pipelines, compound AI orchestration, multi-GPU training mechanics, and validation methodology. These are the reusable, transferable skills — the rest stays proprietary.

---

## 2. High-Performance Infrastructure & CI/CD

### 2.1 Scale Footprint

| Metric | Scrybe AI | Project Maniac |
|---|---|---|
| Total LOC (all repos) | ~460,000 | ~98,000 |
| REST / gRPC endpoints | 110 | (internal API) |
| CI/CD workflows | 32 GitHub Actions | 12 GitHub Actions |
| MCP servers | 12 (ecosystem) | — |
| MCP tools exposed | 62 | — |
| Primary runtime | Python 3.12 / Flask + FastAPI | Python 3.11 / PyTorch |
| Database | MongoDB + PostgreSQL | File-backed Parquet / memmap |

### 2.2 Training Infrastructure (Project Maniac)

- **Compute:** Dual NVIDIA H100 via `torch.multiprocessing`, thread-safe seed initialization, DDP-style concurrent seed execution across GPUs.
- **Mixed precision:** FP16 / BF16 autocast enabled in the v6 pipeline.
- **Attention kernels:** Scaled Dot Product Attention (SDPA) with H100 Flash Attention path when CUDA is available, CPU fallback for CI.
- **Memory strategy:** Memmap-backed NumPy arrays feeding PyTorch tensors on demand, keeping resident RAM low during multi-seed training.
- **Production run footprint:** 5 folds × 15 seeds completes in roughly 40–60 minutes on dual H100; validation mode (2 folds × 5 seeds) in under 10 minutes.

### 2.3 Deployment (Scrybe AI)

- **Container plane:** Azure Container Apps + Azure Container Instances (ACI), built remotely via `az acr build` against Azure Container Registry.
- **Image:** Python 3.12-slim, Gunicorn serving `api.index:app`, pinned dependency set (54 packages) including Flask 3.1, FastAPI 0.115, OpenAI 1.59, `azure-ai-inference`, Firebase Admin, pandas-ta, TA-Lib, nsepython.
- **Self-hosted runners:** GitHub Actions targets `[self-hosted, linux, x64, azure, scrybe]` for cost-controlled scheduled workloads.
- **Observability:** Sentry + OpenTelemetry / Azure Monitor for tracing, logzero for structured logs.

### 2.4 MCP (Model Context Protocol) Ecosystem

The Scrybe Intelligence Protocol (SIP) exposes 12 specialized MCP servers (~9,640 LOC, 62 tools total). Each server is a narrow, schema-strict capability surface an LLM agent can call deterministically:

| Server | Role |
|---|---|
| `core_intelligence` | Conviction retrieval, thesis lookup, comparative analysis |
| `fno_intelligence` | Derivatives analytics, expiry calendar, Greeks, roll mechanics |
| `strategy_lab` | Backtest orchestration, portfolio construction, rebalance sims |
| `market_regime` | Regime detection, breadth analysis, regime-conditional signals |
| `risk_analyzer` | Portfolio VaR, correlation matrices, Greeks aggregation |
| `stock_screener` | Pattern-based discovery, thesis filters |
| `agent_sandbox` | Safe prompt execution, recursive analysis, debug tooling |
| `anomaly_detector` | Statistical outlier detection, event clustering |
| `compliance_engine` | Regulatory / position-limit checks |
| `rebalancing_engine` | Constraint-optimized rebalancing |
| `execution_bridge` | Order-routing adapter layer |
| `sandbox_runner` | Isolated strategy evaluation harness |

### 2.5 CI / CD Topology

Scrybe's 32 workflows split into four categories:

1. **Scheduled analytics runners** — daily-analysis, daily_run, v2_daily_run, discovery-zone-analysis, unified-data-prefetch, update-fundamentals, backfill-close-prices, capture-eod-fno.
2. **Retraining gates** — supervisor-weekly, supervisor-monthly, ipo-trust-automation, milestone_checker.
3. **Execution scheduling** — mis-premarket-scheduler / -execution, mis-squareoff-scheduler.
4. **Deployment & tests** — build-push-acr, deploy-backend-api, ipo-ci, paper-trading-ci, test-aci-setup, ipo-release-gate.

Project Maniac adds a focused 12-workflow set covering Apex backtest reruns, ACI-triggered training, conformal test harness, and dataset refresh.

---

## 3. Compound AI Workflows & Orchestration

### 3.1 Multi-Agent Committee (Scrybe)

The analysis committee (`core/ai_committee_v2.py`) is a **four-agent adversarial deliberation**:

1. **Bull Agent** — generates long-side conviction, entry setup, catalysts.
2. **Bear Agent** — generates short-side conviction, risk factors, thesis-breakers. Runs in parallel with Bull.
3. **Context Agent** — injects macro regime state, sector positioning, event risk.
4. **Arbiter Agent** — final CIO-style verdict; runs only after Bull / Bear complete.

The orchestration is intentionally a **parallel-then-serial DAG**: Bull and Bear fire concurrently to avoid anchoring, Context runs in the same fan-out, then the Arbiter consumes all three structured outputs and emits a single reconciled verdict. Roughly four LLM calls per ticker, two serial chains end-to-end.

### 3.2 Provider Abstraction

`core/ai_providers.py` exposes a `BaseAIProvider` interface implemented by:

- `AzureOpenAIProvider` — OpenAI SDK v1.x against `AzureOpenAI(azure_endpoint, api_key, api_version)`.
- `AzureFoundryProvider` — OpenAI-compatible serverless inference, both global and regional deployments.

Endpoint detection auto-routes between AI Studio (`*.services.ai.azure.com`) and serverless (`/v1/chat/completions`). The factory `get_provider_from_env()` resolves backend by environment, making model swaps a config change, not a code change. Request normalization handles Azure-specific drift (`max_completion_tokens` vs `max_tokens`, `response_format` compatibility, temperature clamping).

### 3.3 Structured-Output Enforcement

Every agent output passes through a strict JSON schema:

- Bull / Bear / Context schemas declare required arrays (`catalysts`, `risk_factors`), enumerated fields (signal ∈ `{BUY, SELL, HOLD}`, confidence ∈ ordinal levels), and typed numeric ranges.
- Arbiter schema is v1-APEX-compatible, emitting `scrybeScore`, `signal`, `confidence`, `score_breakdown`.
- Invalid / truncated JSON triggers a single structured retry with the validation error injected; persistent failures surface as observability alerts, not silent fallbacks.

### 3.4 Daily Call Volume

At full universe coverage the orchestrator drives approximately **6,750 LLM calls per trading day** (universe × agents × retries), batched across Azure deployments with quota-aware throttling. Cost containment comes from:

- Aggressive structured-output caching keyed on input fingerprint.
- Deterministic agent prompts (temperature floor) so identical inputs hit cache.
- Tier routing — cheap models for Context, stronger models for Arbiter.

---

## 4. Data Engineering & Survivorship Bias Mitigation

This is the unglamorous core of the stack — and the part that most retail-grade quant systems skip.

### 4.1 NSE Bhavcopy Archive Pipeline

`src/data/nse_bhavcopy.py` ingests the entire NSE equity Bhavcopy archive from **2005 to present**, handling two incompatible formats:

- **Legacy CSV** (pre-July 2024) — fixed-width schema, older column names.
- **UDiFF** (post-July 2024) — the new unified format with different delimiters, field ordering, and suffix conventions.

Both are normalized into a single internal schema. Corporate action detection is automatic: a discrepancy between `PREVCLOSE` and the prior day's close, beyond a tolerance band, flags a candidate split/bonus event for review.

### 4.2 ISIN-Based Ticker Recycling

Ticker symbols on NSE are reused — a symbol belonging to a delisted company can be reassigned years later. Joining historical data on the ticker column is a classic source of silent data corruption.

The pipeline resolves this by using **ISIN as the primary key** and treating ticker symbols as time-scoped aliases. Deduplication and entity continuity are performed on ISIN, and any ticker ↔ ISIN boundary change is logged as a discontinuity event so the downstream labeler can't accidentally stitch two distinct companies into one series.

### 4.3 Point-in-Time Dynamic Universe

`src/data/nse_universe.py` builds the tradeable universe **dynamically from Bhavcopy state**, not from a present-day constituent list. Properties of this approach:

- **Survivorship bias is natural** — delisted stocks simply stop appearing after their delisting date; they remain in the history up to that date.
- **Trading suspension detection** — zero-volume / zero-delivery days are flagged and excluded from the tradeable set for the affected window.
- **Circuit-breaker filtering** — upper / lower circuit days are identifiable and downstream logic can choose to skip them.
- **SME / penny-stock gating** — volume and price floors remove noise regimes.
- **IPO minimum-history rule** — new listings are held out of the universe until a minimum trading history accrues.

The same mechanism mitigates **lookahead bias**: the fold builder can only see ISINs / prices that were actually observable at the as-of date.

### 4.4 Intermarket & Macro Alignment

Macro and intermarket sources — FRED, FII/DII flows, bulk deals, Nifty50 benchmark, foreign index references, sector indices — are loaded independently and **forward-filled to align with NSE trading calendars**. Each source is versioned and vintage-stamped so that revisions (common in macro data) don't contaminate prior folds.

---

## 5. Model Architecture & Uncertainty Quantification

Project Maniac's predictive layer is a **heterogeneous ensemble** — intentionally mixing inductive biases rather than stacking near-identical models.

### 5.1 Base Learners

**RegimeLeanGRU** (`src/models/regime_lean_gru.py`)
Bidirectional GRU → multi-head temporal attention (Flash Attention path on H100) → **NonlinearFiLM conditioning** gate of the form `gate · (γ·x + β)` where `γ, β` are regime-conditioned affine parameters → dropout-regularized trunk → dual prediction heads (regime head, signal head). The regime feedback path is **detached** so gradients do not leak between heads.

**Mamba / Selective State-Space Model** (`src/models/mamba_model.py`)
A selective S4-style layer with a structured state-transition matrix `(A, B, C, D)`, FFT-based convolution kernel, and SiLU gating. Linear-time complexity means a 252-day lookback costs roughly the same as a 60-day GRU lookback — the primary reason it's in the ensemble.

**Temporal Fusion Transformer** (`src/models/tft_model.py`)
Variable Selection Network for per-timestep feature gating, LSTM encoder, interpretable multi-head attention, Gated Residual Networks throughout, GLU activation for feature interactions. Provides timestep-level interpretability that the GRU and Mamba paths lack.

### 5.2 FiLM Conditioning for Macro-Regime State

FiLM (Feature-wise Linear Modulation) layers are used to **condition the representation on regime state** rather than concatenating regime flags as raw features. The regime vector is projected into per-channel `(γ, β)` affine parameters that multiplicatively and additively modulate the hidden activations. This gives the model a structured, low-parameter way to express regime-dependent behavior without forcing every downstream layer to rediscover the regime signal.

### 5.3 Ensemble Stacking

`src/models/meta_learner.py` combines base predictions (GRU + LightGBM + TFT + Mamba) via either Ridge regression or a 2-layer MLP meta-learner. The meta-learner's training set is built **out-of-fold** — base models produce their predictions on held-out segments, and those predictions (plus regime probabilities, realized volatility, and inter-model disagreement) become the meta-features. This prevents the stacker from exploiting leakage between base training folds and meta training.

### 5.4 Adaptive Conformal Inference (ACI)

`src/models/conformal.py` implements the Gibbs & Candès (2021) ACI procedure: target coverage level `α` is **dynamically adjusted** as miscoverage accumulates, with a learning-rate parameter controlling how aggressively the interval widens / narrows in response to observed coverage drift.

Operationally this produces **calibrated prediction intervals**, not a bare point forecast. The downstream policy layer consumes the interval width as a confidence signal: narrow intervals permit normal position treatment, wide intervals scale the action down, and intervals that straddle zero force an abstention. The specific mapping from interval width to action is proprietary — the architectural point is that uncertainty quantification is a **first-class output**, not a bolt-on.

---

## 6. Rigorous Evaluation & Automated ML-Ops

### 6.1 Walk-Forward Cross-Validation

A **5-fold expanding walk-forward** scheme is used throughout:

| Fold | Train window | Validation window |
|---|---|---|
| 1 | 2005 → 2015 | 2015 → 2017 |
| 2 | 2005 → 2017 | 2017 → 2019 |
| 3 | 2005 → 2019 | 2019 → 2021 |
| 4 | 2005 → 2021 | 2021 → 2023 |
| 5 | 2005 → 2023 | 2023 → 2025 |

A **20-trading-day purge gap** separates each train window from its validation window. The gap is calibrated to exceed the maximum label-generation horizon so that no training sample's forward-looking label can overlap the validation segment.

### 6.2 Triple-Barrier Labeling

Labels are generated via the Lopez de Prado triple-barrier method:

- **Upper barrier** — ATR-scaled profit target.
- **Lower barrier** — ATR-scaled stop.
- **Time barrier** — horizon cap, with a minimum-return floor to prevent degenerate zero-move labels.

The barriers are **asymmetric** by design, which shifts the base-rate of positive labels meaningfully off 50/50 and forces the classifier to learn a *selective* decision surface rather than a noisy coin-flip. Exact barrier multiples are proprietary.

### 6.3 Automated Weekly Retraining & A/B Promotion

The retraining loop is GitHub-Actions-driven against self-hosted Azure runners:

1. **Data refresh** — `unified-data-prefetch` and `update-fundamentals` pull the latest Bhavcopy, F&O, and fundamentals into versioned storage.
2. **Training run** — `supervisor-weekly` fires a full 5-fold × multi-seed retrain on the dual-H100 node.
3. **Fold checkpoints** — per-fold, per-seed `.pt` artifacts are written to `models/fold_checkpoints/` with crash-recovery on resume.
4. **Candidate evaluation** — the freshly trained candidate is run against a held-out, strictly **out-of-sample** window untouched by any fold.
5. **A/B promotion gate** — candidate metrics are compared against the incumbent on a predefined set of criteria (stability, calibration, drawdown envelope, coverage of the conformal intervals). Promotion is automatic only if **all** criteria pass; otherwise the candidate is archived and the incumbent stays live.
6. **Production swap** — promoted weights are tagged in ACR and rolled out via the standard `deploy-backend-api` workflow.

The `test-aci-setup` workflow runs a dedicated conformal-coverage regression on every commit touching the uncertainty layer, so calibration can't silently drift in a PR.

### 6.4 Observability of the Training Itself

Every fold logs seed-level metrics and per-epoch diagnostics; inter-model disagreement on the validation segment is tracked as a first-class metric (wide disagreement on a candidate is itself a promotion-blocker). This is the piece that makes weekly retraining safe: the gate isn't "did loss go down," it's "did the new model behave like a sane member of this model family."

---

## Closing Notes

The two platforms share a common engineering philosophy:

1. **Data integrity is earned, not assumed.** ISIN-keyed entity tracking, point-in-time universe construction, and purged walk-forward folds exist because the cheap versions of each silently corrupt results.
2. **Uncertainty is a product.** Conformal intervals, inter-model disagreement, and the adversarial Bull/Bear committee all exist so the system can express "I don't know" in a machine-readable way.
3. **Orchestration > monolith.** The MCP server topology and the provider-abstraction layer mean individual models / tools can be swapped without touching the decision layer.

What remains deliberately out of scope here: the feature set, the weights, the thresholds, and the policy layer. Those are the edge. Everything above is the scaffolding that makes the edge reproducible.
