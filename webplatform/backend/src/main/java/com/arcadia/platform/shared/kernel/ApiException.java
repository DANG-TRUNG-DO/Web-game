package com.arcadia.platform.shared.kernel;

import org.springframework.http.HttpStatus;

public class ApiException extends RuntimeException {

    private final HttpStatus status;
    private final String title;
    private final String errorType;

    public ApiException(HttpStatus status, String title, String detail) {
        this(status, title, detail, "https://arcadia.local/errors/" + status.value());
    }

    public ApiException(HttpStatus status, String title, String detail, String errorType) {
        super(detail);
        this.status = status;
        this.title = title;
        this.errorType = errorType;
    }

    public HttpStatus getStatus() {
        return status;
    }

    public String getTitle() {
        return title;
    }

    public String getErrorType() {
        return errorType;
    }

    public static ApiException badRequest(String detail) {
        return new ApiException(HttpStatus.BAD_REQUEST, "Bad Request", detail);
    }

    public static ApiException unauthorized(String detail) {
        return new ApiException(HttpStatus.UNAUTHORIZED, "Unauthorized", detail);
    }

    public static ApiException forbidden(String detail) {
        return new ApiException(HttpStatus.FORBIDDEN, "Forbidden", detail);
    }

    public static ApiException notFound(String detail) {
        return new ApiException(HttpStatus.NOT_FOUND, "Not Found", detail);
    }

    public static ApiException conflict(String detail) {
        return new ApiException(HttpStatus.CONFLICT, "Conflict", detail);
    }

    public static ApiException gone(String detail) {
        return new ApiException(HttpStatus.GONE, "Gone", detail);
    }

    public static ApiException tooManyRequests(String detail) {
        return new ApiException(HttpStatus.TOO_MANY_REQUESTS, "Too Many Requests", detail);
    }
}
