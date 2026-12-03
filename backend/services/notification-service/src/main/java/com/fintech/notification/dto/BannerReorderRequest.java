package com.fintech.notification.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;

import java.util.List;
import java.util.UUID;

public class BannerReorderRequest {

    @NotEmpty(message = "Danh sách sắp xếp không được rỗng")
    @Valid
    private List<BannerOrderItem> items;

    public List<BannerOrderItem> getItems() { return items; }
    public void setItems(List<BannerOrderItem> items) { this.items = items; }

    public static class BannerOrderItem {
        @NotNull(message = "Thiếu ID banner")
        private UUID id;

        @NotNull(message = "Thiếu displayOrder")
        @Min(value = 0, message = "displayOrder phải >= 0")
        private Integer displayOrder;

        public UUID getId() { return id; }
        public void setId(UUID id) { this.id = id; }

        public Integer getDisplayOrder() { return displayOrder; }
        public void setDisplayOrder(Integer displayOrder) { this.displayOrder = displayOrder; }
    }
}
