package com.mohitjain.canary.controller;

import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Simulates a service with configurable error rates for canary testing.
 * The /simulate/error endpoint increments the error counter used by
 * the rollback script to decide whether to abort the canary deployment.
 */
@RestController
@RequestMapping("/v1")
@Tag(name = "Health & Metrics", description = "Health checks and simulated error metrics for canary analysis")
public class HealthController {

    private final Counter requestCounter;
    private final Counter errorCounter;
    private final AtomicInteger simulatedErrors = new AtomicInteger(0);

    @Value("${app.version:unknown}")
    private String appVersion;

    public HealthController(MeterRegistry registry) {
        this.requestCounter = Counter.builder("canary.requests.total")
                .description("Total requests handled")
                .tag("type", "request")
                .register(registry);
        this.errorCounter = Counter.builder("canary.errors.total")
                .description("Total errors for canary analysis")
                .tag("type", "error")
                .register(registry);
    }

    @GetMapping("/ping")
    @Operation(summary = "Simple liveness probe")
    public Map<String, Object> ping() {
        requestCounter.increment();
        return Map.of(
                "status", "UP",
                "version", appVersion,
                "timestamp", Instant.now().toString()
        );
    }

    @PostMapping("/simulate/error")
    @Operation(summary = "Simulate an error (increments error counter for canary metrics)")
    public ResponseEntity<Map<String, Object>> simulateError() {
        errorCounter.increment();
        int total = simulatedErrors.incrementAndGet();
        requestCounter.increment();
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(Map.of(
                        "error", "Simulated error for canary testing",
                        "totalSimulatedErrors", total,
                        "version", appVersion
                ));
    }

    @GetMapping("/metrics/canary")
    @Operation(summary = "Custom canary metrics summary (requests, errors, error rate)")
    public Map<String, Object> canaryMetrics() {
        double requests = requestCounter.count();
        double errors = errorCounter.count();
        double errorRate = requests > 0 ? (errors / requests) * 100.0 : 0.0;

        return Map.of(
                "totalRequests", (long) requests,
                "totalErrors", (long) errors,
                "errorRatePercent", Math.round(errorRate * 100.0) / 100.0,
                "version", appVersion
        );
    }
}
