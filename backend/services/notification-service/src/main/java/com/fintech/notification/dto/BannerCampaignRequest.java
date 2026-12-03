package com.fintech.notification.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.Instant;

public class BannerCampaignRequest {

    @Size(max = 255, message = "Tiêu đề banner tối đa 255 ký tự")
    private String name;

    @Size(max = 2000, message = "Mô tả tối đa 2000 ký tự")
    private String description;

    @Size(max = 50, message = "Loại chiến dịch tối đa 50 ký tự")
    private String type;

    @Size(max = 50, message = "Danh mục tối đa 50 ký tự")
    private String category;

    @Size(max = 30, message = "Vị trí hiển thị tối đa 30 ký tự")
    private String placement;

    @Min(value = 0, message = "Thứ tự hiển thị phải >= 0")
    private Integer displayOrder;

    @Size(max = 80, message = "Nhãn badge tối đa 80 ký tự")
    private String badgeText;

    @Size(max = 120, message = "Chữ nhấn nổi bật tối đa 120 ký tự")
    private String highlightText;

    @Size(max = 60, message = "Nhãn nút hành động tối đa 60 ký tự")
    private String buttonText;

    @Size(max = 255, message = "Đường dẫn điều hướng tối đa 255 ký tự")
    private String targetRoute;

    @Size(max = 1000, message = "URL ảnh banner tối đa 1000 ký tự")
    private String imageUrl;

    @Size(max = 1000, message = "URL ảnh thẻ phụ tối đa 1000 ký tự")
    private String cardImageUrl;

    @Min(value = 0, message = "Độ phủ nền phải từ 0% đến 95%")
    @Max(value = 95, message = "Độ phủ nền tối đa 95%")
    private Integer overlayOpacity;

    @Size(max = 20, message = "Màu lớp phủ tối đa 20 ký tự")
    private String overlayColor;

    @Size(max = 16, message = "Tông màu chữ tối đa 16 ký tự")
    private String textTone;

    @Min(value = 0, message = "Target amount phải >= 0")
    private Long targetAmount;

    @Min(value = 0, message = "Reward amount phải >= 0")
    private Long rewardAmount;

    @Min(value = 0, message = "Max reward per user phải >= 0")
    private Long maxRewardPerUser;

    @Min(value = 0, message = "Total reward budget phải >= 0")
    private Long totalRewardBudget;

    @Min(value = 0, message = "Participant limit phải >= 0")
    private Integer participantLimit;

    @NotNull(message = "Ngày bắt đầu không được để trống")
    private Instant startDate;

    @NotNull(message = "Ngày kết thúc không được để trống")
    private Instant endDate;

    private Boolean active = Boolean.TRUE;

    private String rulesJson;

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public String getType() { return type; }
    public void setType(String type) { this.type = type; }

    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }

    public String getPlacement() { return placement; }
    public void setPlacement(String placement) { this.placement = placement; }

    public Integer getDisplayOrder() { return displayOrder; }
    public void setDisplayOrder(Integer displayOrder) { this.displayOrder = displayOrder; }

    public String getBadgeText() { return badgeText; }
    public void setBadgeText(String badgeText) { this.badgeText = badgeText; }

    public String getHighlightText() { return highlightText; }
    public void setHighlightText(String highlightText) { this.highlightText = highlightText; }

    public String getButtonText() { return buttonText; }
    public void setButtonText(String buttonText) { this.buttonText = buttonText; }

    public String getTargetRoute() { return targetRoute; }
    public void setTargetRoute(String targetRoute) { this.targetRoute = targetRoute; }

    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }

    public String getCardImageUrl() { return cardImageUrl; }
    public void setCardImageUrl(String cardImageUrl) { this.cardImageUrl = cardImageUrl; }

    public Integer getOverlayOpacity() { return overlayOpacity; }
    public void setOverlayOpacity(Integer overlayOpacity) { this.overlayOpacity = overlayOpacity; }

    public String getOverlayColor() { return overlayColor; }
    public void setOverlayColor(String overlayColor) { this.overlayColor = overlayColor; }

    public String getTextTone() { return textTone; }
    public void setTextTone(String textTone) { this.textTone = textTone; }

    public Long getTargetAmount() { return targetAmount; }
    public void setTargetAmount(Long targetAmount) { this.targetAmount = targetAmount; }

    public Long getRewardAmount() { return rewardAmount; }
    public void setRewardAmount(Long rewardAmount) { this.rewardAmount = rewardAmount; }

    public Long getMaxRewardPerUser() { return maxRewardPerUser; }
    public void setMaxRewardPerUser(Long maxRewardPerUser) { this.maxRewardPerUser = maxRewardPerUser; }

    public Long getTotalRewardBudget() { return totalRewardBudget; }
    public void setTotalRewardBudget(Long totalRewardBudget) { this.totalRewardBudget = totalRewardBudget; }

    public Integer getParticipantLimit() { return participantLimit; }
    public void setParticipantLimit(Integer participantLimit) { this.participantLimit = participantLimit; }

    public Instant getStartDate() { return startDate; }
    public void setStartDate(Instant startDate) { this.startDate = startDate; }

    public Instant getEndDate() { return endDate; }
    public void setEndDate(Instant endDate) { this.endDate = endDate; }

    public Boolean getActive() { return active; }
    public void setActive(Boolean active) { this.active = active; }

    public String getRulesJson() { return rulesJson; }
    public void setRulesJson(String rulesJson) { this.rulesJson = rulesJson; }
}
