<div align="center">

# ⚡ Algorithmic Infrastructure Portfolio

**Reference architecture for a large-scale Quantitative ML platform and Multi-Agent LLM ecosystem.**

<br />

[![CI](https://img.shields.io/github/actions/workflow/status/vighriday/algorithmic-infrastructure-portfolio/ci.yml?branch=main&label=CI&logo=githubactions&logoColor=white&style=for-the-badge)](https://github.com/vighriday/algorithmic-infrastructure-portfolio/actions/workflows/ci.yml)
[![CodeQL](https://img.shields.io/github/actions/workflow/status/vighriday/algorithmic-infrastructure-portfolio/codeql.yml?branch=main&label=CodeQL&logo=github&style=for-the-badge)](https://github.com/vighriday/algorithmic-infrastructure-portfolio/actions/workflows/codeql.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-4c1?style=for-the-badge)](LICENSE)
[![Python](https://img.shields.io/badge/Python-3.11%2B-3776AB?style=for-the-badge&logo=python&logoColor=white)](https://www.python.org/)
[![PyTorch](https://img.shields.io/badge/PyTorch-2.3%2Bcu121-EE4C2C?style=for-the-badge&logo=pytorch&logoColor=white)](https://pytorch.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.115-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Azure](https://img.shields.io/badge/Azure-AKS%20%7C%20OpenAI-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://docs.docker.com/compose/)

<sub>Production-grade scaffolding • Microservice topology • GPU-aware ML worker • Agentic LLM runtime • Azure-native IaC</sub>

</div>

---

## 🧭 Overview

This repository is the **public architectural blueprint** for a two-part systems portfolio:

| Pillar | Purpose |
|---|---|
| 🧠 **Quantitative ML Platform** | Low-latency signal generation, backtesting, and live-trading inference over tick-level market data. |
| 🤖 **Multi-Agent LLM Ecosystem** | Orchestrated agent graphs grounded in a proprietary retrieval stack, backed by Azure OpenAI + Anthropic. |

The full systems design — service mesh, data contracts, failure modes, capacity plan — lives in **[`ARCHITECTURE_REPORT.md`](ARCHITECTURE_REPORT.md)**.

> ⚠️ **Public scaffold only.** Proprietary trading logic, model weights, and private agent prompts are intentionally excluded from this repository.

---

## 🏛️ Topology

```
                       ┌─────────────────────────────┐
   clients ───HTTPS──▶ │       fastapi-backend       │  :8000
                       │   (auth, rate-limit, OTEL)  │
                       └──────┬──────────┬───────────┘
                              │          │
                  ┌───────────▼──┐   ┌───▼────────────┐
                  │  redis-cache │   │   ml-worker    │
                  │   (hot TTL)  │   │  (CUDA 12.1)   │
                  └───────┬──────┘   └───┬────────────┘
                          │              │
                  ┌───────▼──────────────▼────────┐
                  │         postgres-db           │
                  │  (orders / positions / meta)  │
                  └───────────────────────────────┘
```

---

## 📂 Repository Layout

```
.
├── .github/                  # CI, CodeQL, Dependabot, PR & issue templates
│   └── workflows/            # GitHub Actions pipelines
├── infrastructure/
│   └── azure/                # Bicep / Terraform modules (AKS, Key Vault, Front Door)
├── src/
│   ├── api/                  # FastAPI gateway + Dockerfile
│   ├── core_ml/              # Model training, inference, agent graphs
│   └── data_pipelines/       # Ingestion, feature store, stream processing
├── tests/                    # unit / integration / e2e
├── docker-compose.yml        # local microservice stack
├── pyproject.toml            # ruff / black / mypy / coverage
├── pytest.ini                # test harness + markers
├── requirements.txt          # pinned prod dependencies
├── Makefile                  # one-command dev workflow
└── ARCHITECTURE_REPORT.md    # full system design document
```

---

## 🚀 Quick Start

```bash
# 1. Clone
git clone https://github.com/vighriday/algorithmic-infrastructure-portfolio.git
cd algorithmic-infrastructure-portfolio

# 2. Bootstrap local Python env
make install

# 3. Spin up the microservice mesh
make up

# 4. Tail logs
make logs

# 5. Run the test suite
make test-fast
```

The FastAPI gateway will be reachable at <http://localhost:8000/docs>.

---

## 🧰 Tech Stack

<table>
<tr>
<td valign="top" width="33%">

**🧠 ML / Quant**
- PyTorch 2.3 (CUDA 12.1)
- LightGBM · XGBoost · CatBoost
- Polars · PyArrow · NumPy · Numba
- MLflow · Optuna · Hydra · DVC

</td>
<td valign="top" width="33%">

**🔌 Services**
- FastAPI · Uvicorn · Pydantic v2
- Postgres 16 · MongoDB · Redis 7
- Kafka · RabbitMQ · Celery
- OpenTelemetry · Prometheus · Sentry

</td>
<td valign="top" width="33%">

**☁️ Cloud / LLM**
- Azure AKS · Key Vault · Cosmos · Service Bus
- Azure OpenAI · Anthropic
- LangChain · LangGraph
- Qdrant · FAISS · Chroma

</td>
</tr>
</table>

---

## 🛡️ Engineering Standards

- **Typed throughout** — `mypy --strict` gate on every PR.
- **Security-first** — Trivy, Gitleaks, CodeQL, SBOM on every commit.
- **Reproducible builds** — pinned deps, multi-stage Dockerfiles, deterministic hashes.
- **Observability by default** — every service emits OTEL traces, Prometheus metrics, and structured JSON logs.
- **≥ 80% coverage** — enforced by `pytest --cov-fail-under=80`.

---

## 📐 Architecture Documents

| Document | Purpose |
|---|---|
| [`ARCHITECTURE_REPORT.md`](ARCHITECTURE_REPORT.md) | Complete systems design, data flows, capacity plan |
| [`infrastructure/azure/`](infrastructure/azure/) | Cloud topology — AKS, networking, identity, IaC |
| [`.github/workflows/`](.github/workflows/) | CI/CD pipeline definitions |

---

## 🤝 Contributing

Fork, branch, PR. All PRs go through the [template checklist](.github/PULL_REQUEST_TEMPLATE.md) and must clear CI (lint, typecheck, test, security scan, docker build).

```bash
make precommit    # format + lint + typecheck locally
make test         # full suite with coverage
```

---

## 📄 License

[MIT](LICENSE) © 2026 vighriday
