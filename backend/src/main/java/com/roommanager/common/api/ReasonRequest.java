package com.roommanager.common.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ReasonRequest(
        @NotBlank(message = "A reason is required")
        @Size(max = 500, message = "Reason must be at most 500 characters")
        String reason
) {
    public ReasonRequest {
        reason = reason == null ? null : reason.trim();
    }
}
