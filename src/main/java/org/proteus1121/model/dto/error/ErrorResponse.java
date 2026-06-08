package org.proteus1121.model.dto.error;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.LocalDateTime;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record ErrorResponse(
    int status,
    String message,
    String error,
    LocalDateTime timestamp,
    String path,
    String details
) {
    public ErrorResponse(int status, String message, String error, String path) {
        this(status, message, error, LocalDateTime.now(), path, null);
    }

    public ErrorResponse(int status, String message, String error, String path, String details) {
        this(status, message, error, LocalDateTime.now(), path, details);
    }
}
