package com.arcadia.platform.shared.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Arrays;
import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    public static final String SERVICE_API_KEY_HEADER = "X-Service-Api-Key";

    private final ProblemDetailSecurityHandlers securityHandlers;
    private final List<String> allowedOrigins;

    public SecurityConfig(
            ProblemDetailSecurityHandlers securityHandlers,
            @Value("${arcadia.cors.allowed-origins:http://localhost:3000,http://localhost:5173}") String allowedOriginsCsv
    ) {
        this.securityHandlers = securityHandlers;
        this.allowedOrigins = Arrays.stream(allowedOriginsCsv.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .toList();
    }

    @Bean
    @Order(1)
    public SecurityFilterChain internalApiSecurityFilterChain(HttpSecurity http) throws Exception {
        http
                .securityMatcher("/internal/**")
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth.anyRequest().permitAll())
                .addFilterBefore(new ServiceApiKeyPresenceFilter(securityHandlers), UsernamePasswordAuthenticationFilter.class)
                .exceptionHandling(eh -> eh
                        .authenticationEntryPoint(securityHandlers)
                        .accessDeniedHandler(securityHandlers));
        return http.build();
    }

    @Bean
    @Order(2)
    public SecurityFilterChain publicAndUserApiSecurityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(AbstractHttpConfigurer::disable)
                .cors(cors -> cors.configurationSource(corsConfigurationSource()))
                .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers("/actuator/health", "/actuator/info", "/actuator/prometheus").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/v1/games", "/api/v1/games/*", "/api/v1/games/*/leaderboard").permitAll()
                        .requestMatchers("/api/v1/players/me", "/api/v1/players/me/**").authenticated()
                        .requestMatchers(HttpMethod.GET, "/api/v1/players/*").permitAll()
                        .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                        .anyRequest().authenticated()
                )
                .oauth2ResourceServer(oauth2 -> oauth2
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(new KeycloakJwtAuthenticationConverter()))
                        .authenticationEntryPoint(securityHandlers)
                )
                .exceptionHandling(eh -> eh
                        .authenticationEntryPoint(securityHandlers)
                        .accessDeniedHandler(securityHandlers));
        return http.build();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOrigins(allowedOrigins);
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("Authorization", "Content-Type", "X-Correlation-Id", "Accept"));
        config.setExposedHeaders(List.of("X-Correlation-Id"));
        config.setAllowCredentials(true);
        config.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }

    private static final class ServiceApiKeyPresenceFilter extends OncePerRequestFilter {

        private final ProblemDetailSecurityHandlers handlers;

        private ServiceApiKeyPresenceFilter(ProblemDetailSecurityHandlers handlers) {
            this.handlers = handlers;
        }

        @Override
        protected void doFilterInternal(
                HttpServletRequest request,
                HttpServletResponse response,
                FilterChain filterChain
        ) throws ServletException, IOException {
            String apiKey = request.getHeader(SERVICE_API_KEY_HEADER);
            if (apiKey == null || apiKey.isBlank()) {
                handlers.writeProblem(
                        response,
                        request,
                        HttpStatus.UNAUTHORIZED,
                        "Unauthorized",
                        "Missing required header: " + SERVICE_API_KEY_HEADER
                );
                return;
            }
            filterChain.doFilter(request, response);
        }
    }
}
