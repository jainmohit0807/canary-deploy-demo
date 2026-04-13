# Canary Deploy Demo

[![Canary Deployment](https://github.com/jainmohit0807/canary-deploy-demo/actions/workflows/canary-deploy.yml/badge.svg)](https://github.com/jainmohit0807/canary-deploy-demo/actions/workflows/canary-deploy.yml)
[![Java](https://img.shields.io/badge/Java-21-ED8B00?logo=openjdk)](https://openjdk.org/)
[![Spring Boot](https://img.shields.io/badge/Spring_Boot-3.3-6DB33F?logo=springboot)](https://spring.io/projects/spring-boot)
[![Docker](https://img.shields.io/badge/Docker-Multi--Stage-2496ED?logo=docker)](https://www.docker.com/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A **canary deployment demonstration** with progressive rollout, automated health gates, and instant rollback. Built with Spring Boot 3.3, Docker multi-stage builds, and GitHub Actions. Features Nginx-based traffic splitting, Prometheus metrics for canary analysis, and bash scripts mirroring production Screwdriver CI/CD canary pipeline patterns.

> **Mirrors production canary pipelines deploying to 80M+ users with automated rollback.**

---

## Deployment Strategy

```
┌──────────────────────────────────────────────────────────────────────┐
│                       Canary Deployment Flow                          │
│                                                                        │
│   ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐      │
│   │  BUILD    │───▶│  10%     │───▶│  50%     │───▶│  100%    │      │
│   │  & TEST   │    │  CANARY  │    │  CANARY  │    │  PROMOTED│      │
│   └──────────┘    └────┬─────┘    └────┬─────┘    └──────────┘      │
│                        │               │                              │
│                   ┌────▼─────┐    ┌────▼─────┐                       │
│                   │ HEALTH   │    │ HEALTH   │                       │
│                   │ GATE     │    │ GATE     │                       │
│                   │ err < 5% │    │ err < 5% │                       │
│                   └────┬─────┘    └────┬─────┘                       │
│                        │ FAIL          │ FAIL                        │
│                   ┌────▼───────────────▼─────┐                       │
│                   │      AUTO-ROLLBACK        │                       │
│                   │   100% → Stable Version   │                       │
│                   └───────────────────────────┘                       │
└──────────────────────────────────────────────────────────────────────┘
```

### Detailed Flowchart

```mermaid
flowchart TD
    A[Push to main / Tag vX.Y.Z] --> B[Build & Test]
    B --> C{Tests pass?}
    C -->|No| Z[❌ Pipeline fails]
    C -->|Yes| D[Build Docker image with version tag]
    D --> E[Deploy canary alongside stable]
    E --> F[Health check both instances]
    F --> G{Both healthy?}
    G -->|No| R[🔄 ROLLBACK]
    G -->|Yes| H[Route 10% traffic to canary]
    H --> I[Soak period — collect metrics]
    I --> J{Error rate < 5%?}
    J -->|No| R
    J -->|Yes| K[Route 50% traffic to canary]
    K --> L[Soak period — collect metrics]
    L --> M{Error rate < 5%?}
    M -->|No| R
    M -->|Yes| N[Route 100% traffic to canary]
    N --> O[Final soak period]
    O --> P{Error rate < 5%?}
    P -->|No| R
    P -->|Yes| Q[✅ Canary PROMOTED — deployment complete]
    R --> S[Route 100% to stable]
    S --> T[Stop canary container]
    T --> U[❌ Deployment rolled back]
```

---

## Key Features

| Feature | Description |
|---|---|
| **Progressive Rollout** | 10% → 50% → 100% with configurable soak time between stages |
| **Automated Health Gates** | Error rate checked against threshold at each stage |
| **Instant Rollback** | Automatic rollback on threshold breach — 100% traffic returns to stable |
| **Multi-Stage Docker** | Optimised build: JDK for compilation, JRE for runtime |
| **Version Tracking** | `APP_VERSION` baked into Docker image and exposed via `/v1/version` |
| **Prometheus Metrics** | Custom `canary.requests.total` and `canary.errors.total` counters |
| **Error Simulation** | POST `/v1/simulate/error` to test rollback behaviour |
| **Nginx Traffic Split** | Weighted upstream for precise traffic percentage control |
| **GitHub Actions** | Full CI/CD pipeline with build → deploy → verify → rollback |

---

## Quick Start

### Prerequisites
- Docker & Docker Compose
- Java 21 (for local development)

### Run Locally

```bash
git clone https://github.com/jainmohit0807/canary-deploy-demo.git
cd canary-deploy-demo

# Start stable + canary + nginx load balancer
docker compose up -d --build

# Check health of both instances
./scripts/health-check.sh

# Run canary deployment (10% → 50% → 100%)
./scripts/canary-deploy.sh 1.1.0
```

### Simulate Rollback

```bash
# Inject errors into canary to trigger auto-rollback
for i in $(seq 1 20); do
  curl -sf -X POST http://localhost:8081/v1/simulate/error > /dev/null
done

# Now run canary deploy — it will detect high error rate and rollback
./scripts/canary-deploy.sh 1.1.0

# Or manually rollback
./scripts/rollback.sh
```

### IntelliJ IDEA

1. **Open** the project folder.
2. **Maven** → **Reload All Maven Projects**.
3. **Settings → Build Tools → Maven** → **User settings**: Override → `.mvn/settings-public.xml`.
4. **Run** `CanaryDemoApplication.java` — no profiles needed.

---

## API Reference

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/v1/version` | Current version and deployment metadata |
| GET | `/v1/info` | Service info (version, Java, uptime) |
| GET | `/v1/ping` | Liveness probe (increments request counter) |
| POST | `/v1/simulate/error` | Simulate an error (increments error counter) |
| GET | `/v1/metrics/canary` | Custom canary metrics (requests, errors, error rate %) |
| GET | `/actuator/prometheus` | Full Prometheus metrics scrape endpoint |

### Example: Check Canary Metrics

```bash
curl http://localhost:8081/v1/metrics/canary
```

Response:
```json
{
  "totalRequests": 1523,
  "totalErrors": 12,
  "errorRatePercent": 0.79,
  "version": "1.1.0-canary"
}
```

---

## Scripts

| Script | Purpose |
|---|---|
| `scripts/canary-deploy.sh <version>` | Progressive rollout with health gates |
| `scripts/rollback.sh` | Instant rollback to stable version |
| `scripts/health-check.sh` | Report health and metrics for both instances |
| `scripts/nginx.conf` | Nginx config with weighted upstream (modified by deploy script) |

### Configuration (Environment Variables)

| Variable | Default | Description |
|---|---|---|
| `CANARY_HOST` | `http://localhost:8081` | Canary instance URL |
| `STABLE_HOST` | `http://localhost:8080` | Stable instance URL |
| `ERROR_THRESHOLD` | `5` | Max error rate % before rollback |
| `SOAK_SECONDS` | `30` | Wait time per deployment stage |

---

## Tech Stack

| Layer | Technology |
|---|---|
| Runtime | Java 21, Spring Boot 3.3 |
| Metrics | Micrometer + Prometheus |
| Containerization | Docker multi-stage build |
| Load Balancer | Nginx (weighted upstream) |
| CI/CD | GitHub Actions (canary pipeline) |
| Scripting | Bash (deploy, rollback, health check) |
| API Docs | SpringDoc OpenAPI 2.6 |
| Testing | JUnit 5, MockMvc |

---

## Project Structure

```
canary-deploy-demo/
├── .github/workflows/
│   └── canary-deploy.yml   # Full CI/CD pipeline
├── scripts/
│   ├── canary-deploy.sh    # Progressive rollout script
│   ├── rollback.sh         # Auto-rollback script
│   ├── health-check.sh     # Health & metrics reporter
│   └── nginx.conf          # Traffic splitting config
├── src/main/java/com/mohitjain/canary/
│   ├── controller/
│   │   ├── VersionController.java   # Version + deployment info
│   │   └── HealthController.java    # Metrics + error simulation
│   └── config/
│       └── OpenApiConfig.java
├── Dockerfile              # Multi-stage build with version arg
├── docker-compose.yml      # Stable + canary + nginx LB
└── pom.xml
```

---

## Testing

```bash
# Unit tests
./mvnw test

# Integration test of canary flow (Docker required)
docker compose up -d --build
./scripts/health-check.sh
./scripts/canary-deploy.sh 1.1.0
```

---

## Roadmap

- [ ] Kubernetes Ingress canary annotations (nginx-ingress)
- [ ] Istio VirtualService traffic splitting
- [ ] Grafana dashboard for canary comparison
- [ ] Automated load testing during soak period (k6 / Gatling)
- [ ] Slack/PagerDuty webhook notifications
- [ ] ArgoCD Rollouts integration
- [ ] A/B testing variant with feature flags

---

## Contributing

Contributions are welcome! Please open an issue first to discuss proposed changes.

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.

---

## Author

**Mohit Jain** — Tech Lead | Backend Engineering
[GitHub](https://github.com/jainmohit0807) · [LinkedIn](https://linkedin.com/in/mohit-jain-264296115) · [Blog](https://jainmohit0807.hashnode.dev)
