package com.arcadia.cardwar.session;

import com.arcadia.cardwar.config.CardWarProperties;
import com.arcadia.cardwar.shared.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Component
public class PlatformRedeemClient {

    private static final Logger log = LoggerFactory.getLogger(PlatformRedeemClient.class);
    private static final String GAME_SLUG = "card-war";

    private final RestClient restClient;
    private final CardWarProperties.Platform platformProps;

    public PlatformRedeemClient(CardWarProperties properties) {
        this.platformProps = properties.platform();
        HttpClient httpClient = HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(5))
                .build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
        requestFactory.setReadTimeout(Duration.ofSeconds(5));
        this.restClient = RestClient.builder()
                .baseUrl(platformProps.internalApiUrl())
                .requestFactory(requestFactory)
                .build();
    }

    public RedeemedTicket redeem(String ticket) {
        try {
            RedeemedTicket response = restClient.post()
                    .uri("/internal/v1/launch-tickets/redeem")
                    .header("X-Service-Api-Key", platformProps.serviceApiKey())
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of(
                            "ticket", ticket,
                            "gameSlug", GAME_SLUG
                    ))
                    .retrieve()
                    .body(RedeemedTicket.class);

            if (response == null || response.playerId() == null) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, "Unauthorized", "Invalid redeem response from Platform");
            }
            return response;
        } catch (HttpClientErrorException ex) {
            HttpStatus status = HttpStatus.resolve(ex.getStatusCode().value());
            if (status == HttpStatus.CONFLICT) {
                throw new ApiException(HttpStatus.CONFLICT, "Ticket Already Used", "Launch ticket has already been consumed");
            }
            if (status == HttpStatus.GONE) {
                throw new ApiException(HttpStatus.GONE, "Ticket Expired", "Launch ticket has expired");
            }
            if (status == HttpStatus.FORBIDDEN) {
                throw new ApiException(HttpStatus.FORBIDDEN, "Forbidden", "Launch ticket does not belong to Card War");
            }
            throw new ApiException(HttpStatus.UNAUTHORIZED, "Unauthorized", "Launch ticket rejected by Platform");
        } catch (ApiException ex) {
            throw ex;
        } catch (Exception ex) {
            log.error("Failed to call Platform redeem API at {}: {}", platformProps.internalApiUrl(), ex.getMessage(), ex);
            throw new ApiException(HttpStatus.BAD_GATEWAY, "Platform Unavailable", "Unable to reach Platform redeem API");
        }
    }

    public record RedeemedTicket(
            UUID launchId,
            UUID playerId,
            String displayName,
            String avatarUrl,
            List<String> roles
    ) {}
}
