package com.fintech.notification.dto;

import jakarta.validation.constraints.NotNull;

public class BannerStatusRequest {

    @NotNull(message = "Trạng thái active không được để trống")
    private Boolean active;

    public BannerStatusRequest() {
    }

    public BannerStatusRequest(Boolean active) {
        this.active = active;
    }

    public Boolean getActive() { return active; }
    public void setActive(Boolean active) { this.active = active; }
}
