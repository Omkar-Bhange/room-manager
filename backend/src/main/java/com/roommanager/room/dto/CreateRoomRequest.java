package com.roommanager.room.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;

public record CreateRoomRequest(
        @NotBlank(message = "Room name is required")
        @Size(min = 2, max = 100, message = "Room name must be between 2 and 100 characters")
        String name,

        @PositiveOrZero(message = "Monthly rent must be zero or positive")
        Long monthlyRentPaise,

        @Min(value = 1, message = "Rent due day must be between 1 and 28")
        @Max(value = 28, message = "Rent due day must be between 1 and 28")
        Short rentDueDay,

        @PositiveOrZero(message = "Default parcel rate must be zero or positive")
        Long defaultParcelRatePaise,

        Boolean managerInCookingGroup,

        Boolean managerUsesDailyParcel
) {
    public CreateRoomRequest {
        name = name == null ? null : name.trim();
    }
}
