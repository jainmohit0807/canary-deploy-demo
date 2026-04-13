package com.mohitjain.canary.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.info.License;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI canaryDemoOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("Canary Deploy Demo API")
                        .description("Service endpoints for canary deployment testing — "
                                + "version tracking, health checks, and simulated error metrics.")
                        .version("1.0.0")
                        .license(new License().name("MIT"))
                        .contact(new Contact().name("Mohit Jain").url("https://github.com/jainmohit0807")));
    }
}
