# ============================================================
# Multi-stage Docker build — optimised for canary deployments.
#
# Stage 1: Build the application using Maven
# Stage 2: Minimal JRE image with non-root user
#
# Build args:
#   APP_VERSION — baked into the image for canary version tracking
# ============================================================

FROM eclipse-temurin:21-jdk-alpine AS build
WORKDIR /app

COPY pom.xml .
COPY src ./src

RUN apk add --no-cache maven \
    && mvn clean package -DskipTests -q \
    && mv target/*.jar app.jar

# ---

FROM eclipse-temurin:21-jre-alpine
WORKDIR /app

ARG APP_VERSION=1.0.0
ENV APP_VERSION=${APP_VERSION}

LABEL maintainer="Mohit Jain <jainmohit0807@gmail.com>"
LABEL version="${APP_VERSION}"
LABEL description="Canary Deploy Demo — version-tagged for progressive rollout"

RUN apk add --no-cache wget && addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=build /app/app.jar app.jar

USER appuser

EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --start-period=20s --retries=3 \
    CMD wget -qO- http://localhost:8080/actuator/health || exit 1

ENTRYPOINT java -XX:+UseG1GC -XX:MaxRAMPercentage=75.0 -Dapp.version=${APP_VERSION} -jar app.jar
