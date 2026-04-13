# Architecture

## Canary Deployment Overview

```mermaid
graph TB
    subgraph "CI/CD Pipeline"
        PUSH[Git Push / Tag] --> BUILD[Build & Test]
        BUILD --> DOCKER[Build Docker Image]
        DOCKER --> DEPLOY[Deploy Canary]
    end

    subgraph "Runtime Environment"
        LB[Nginx Load Balancer :80]
        LB -->|weight: 90| STABLE[Stable v1.0.0 :8080]
        LB -->|weight: 10| CANARY[Canary v1.1.0 :8081]
    end

    subgraph "Health Gate"
        CANARY --> METRICS[/v1/metrics/canary]
        METRICS --> CHECK{Error Rate < 5%?}
        CHECK -->|Yes| PROMOTE[Increase Traffic %]
        CHECK -->|No| ROLLBACK[Auto-Rollback]
    end

    DEPLOY --> LB
    PROMOTE --> LB
    ROLLBACK --> LB
```

## Deployment Stages

```mermaid
sequenceDiagram
    participant CI as GitHub Actions
    participant LB as Nginx LB
    participant S as Stable (v1.0)
    participant C as Canary (v1.1)

    CI->>C: Deploy canary container
    CI->>LB: Set weight: stable=90, canary=10

    Note over LB,C: Stage 1: 10% traffic (soak 30s)
    CI->>C: GET /v1/metrics/canary
    C-->>CI: errorRate: 0.8%
    CI->>CI: Gate PASSED (0.8% < 5%)

    CI->>LB: Set weight: stable=50, canary=50
    Note over LB,C: Stage 2: 50% traffic (soak 30s)
    CI->>C: GET /v1/metrics/canary
    C-->>CI: errorRate: 1.2%
    CI->>CI: Gate PASSED (1.2% < 5%)

    CI->>LB: Set weight: stable=0, canary=100
    Note over LB,C: Stage 3: 100% traffic (soak 30s)
    CI->>C: GET /v1/metrics/canary
    C-->>CI: errorRate: 0.9%
    CI->>CI: Gate PASSED — PROMOTED ✅

```

## Rollback Flow

```mermaid
sequenceDiagram
    participant CI as GitHub Actions
    participant LB as Nginx LB
    participant S as Stable (v1.0)
    participant C as Canary (v1.1)

    Note over LB,C: Stage 2: 50% traffic
    CI->>C: GET /v1/metrics/canary
    C-->>CI: errorRate: 8.5%
    CI->>CI: Gate FAILED (8.5% > 5%) ❌

    CI->>LB: Set weight: stable=100, canary=0
    CI->>C: docker stop canary
    CI->>CI: Deployment ROLLED BACK
```

## Docker Multi-Stage Build

```mermaid
graph LR
    subgraph "Stage 1: Build"
        JDK[eclipse-temurin:21-jdk-alpine]
        JDK --> MVN[Maven build]
        MVN --> JAR[app.jar]
    end

    subgraph "Stage 2: Runtime"
        JRE[eclipse-temurin:21-jre-alpine]
        JRE --> USER[Non-root user]
        USER --> APP[app.jar + APP_VERSION]
    end

    JAR -->|COPY --from=build| APP
```

## Metrics Architecture

```mermaid
graph TB
    subgraph "Application"
        REQ[Request] --> CTR[Micrometer Counter]
        ERR[Error] --> ECTR[Error Counter]
    end

    subgraph "Endpoints"
        CTR --> PROM[/actuator/prometheus]
        ECTR --> PROM
        CTR --> CUSTOM[/v1/metrics/canary]
        ECTR --> CUSTOM
    end

    subgraph "Canary Analysis"
        CUSTOM --> SCRIPT[canary-deploy.sh]
        SCRIPT --> GATE{Error Rate < Threshold?}
        GATE -->|Yes| ADVANCE[Next Stage]
        GATE -->|No| ROLLBACK[rollback.sh]
    end
```
