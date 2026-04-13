package com.mohitjain.canary.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.lang.management.ManagementFactory;
import java.time.Instant;
import java.util.Map;

@RestController
@RequestMapping("/v1")
@Tag(name = "Version", description = "Version and deployment info")
public class VersionController {

    @Value("${app.version:unknown}")
    private String appVersion;

    @Value("${HOSTNAME:localhost}")
    private String hostname;

    @Value("${canary.enabled:false}")
    private boolean canaryEnabled;

    @GetMapping("/version")
    @Operation(summary = "Get current application version and deployment metadata")
    public Map<String, Object> getVersion() {
        return Map.of(
                "version", appVersion,
                "hostname", hostname,
                "canary", canaryEnabled,
                "timestamp", Instant.now().toString()
        );
    }

    @GetMapping("/info")
    @Operation(summary = "Deployment info for canary analysis")
    public Map<String, Object> getInfo() {
        return Map.of(
                "service", "canary-deploy-demo",
                "version", appVersion,
                "canary", canaryEnabled,
                "javaVersion", System.getProperty("java.version"),
                "uptime", formatUptime()
        );
    }

    private String formatUptime() {
        long uptime = ManagementFactory.getRuntimeMXBean().getUptime();
        long seconds = uptime / 1000;
        return String.format("%dd %dh %dm %ds",
                seconds / 86400, (seconds % 86400) / 3600,
                (seconds % 3600) / 60, seconds % 60);
    }
}
