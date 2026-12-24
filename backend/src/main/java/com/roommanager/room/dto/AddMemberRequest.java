package com.roommanager.room.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record AddMemberRequest(
        @NotBlank(message = "Member name is required")
        @Size(min = 2, max = 100, message = "Member name must be between 2 and 100 characters")
        String name,

        @Pattern(regexp = "^$|^[+]?[0-9\\s-]{7,20}$", message = "Please enter a valid phone number")
        String phone,

        Boolean inCookingGroup,

        Boolean usesDailyParcel
) {
    public AddMemberRequest {
        name = name == null ? null : name.trim();
        phone = phone == null ? null : phone.trim();
    }
}
