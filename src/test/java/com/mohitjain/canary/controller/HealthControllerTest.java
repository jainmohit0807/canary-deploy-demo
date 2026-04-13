package com.mohitjain.canary.controller;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class HealthControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void ping_returnsUpStatus() throws Exception {
        mockMvc.perform(get("/v1/ping"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"))
                .andExpect(jsonPath("$.version").exists());
    }

    @Test
    void simulateError_returns500AndIncrementsCounter() throws Exception {
        mockMvc.perform(post("/v1/simulate/error"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.totalSimulatedErrors").exists());
    }

    @Test
    void canaryMetrics_returnsMetricsSummary() throws Exception {
        mockMvc.perform(get("/v1/metrics/canary"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalRequests").exists())
                .andExpect(jsonPath("$.totalErrors").exists())
                .andExpect(jsonPath("$.errorRatePercent").exists());
    }

    @Test
    void version_returnsDeploymentInfo() throws Exception {
        mockMvc.perform(get("/v1/version"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").exists())
                .andExpect(jsonPath("$.canary").exists());
    }

    @Test
    void info_returnsServiceMetadata() throws Exception {
        mockMvc.perform(get("/v1/info"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.service").value("canary-deploy-demo"))
                .andExpect(jsonPath("$.javaVersion").exists());
    }
}
