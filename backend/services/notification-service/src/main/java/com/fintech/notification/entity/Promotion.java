package com.fintech.notification.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "promotions")
public class Promotion {

    @Id
    @Column(name = "id", nullable = false, updatable = false)
    private UUID id;

    @Column(name = "name", nullable = false, length = 255)
    private String name;

    @Column(name = "description", columnDefinition = "TEXT")
    private String description;

    @Column(name = "type", nullable = false, length = 50)
    private String type;

    @Column(name = "target_amount")
    private Long targetAmount = 0L;

    @Column(name = "reward_amount")
    private Long rewardAmount = 0L;

    @Column(name = "max_reward_per_user")
    private Long maxRewardPerUser = 0L;

    @Column(name = "total_reward_budget")
    private Long totalRewardBudget = 0L;

    @Column(name = "reward_claimed", nullable = false)
    private Long rewardClaimed = 0L;

    @Column(name = "participant_limit")
    private Integer participantLimit = 0;

    @Column(name = "participants_count", nullable = false)
    private Integer participantsCount = 0;

    @Column(name = "start_date", nullable = false)
    private Instant startDate;

    @Column(name = "end_date", nullable = false)
    private Instant endDate;

    @Column(name = "is_active", nullable = false)
    private boolean active = true;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "rules_json", columnDefinition = "jsonb")
    private String rulesJson;

    @Column(name = "placement", nullable = false, length = 30)
    private String placement = "ALL";

    @Column(name = "display_order", nullable = false)
    private Integer displayOrder = 0;

    @Column(name = "category", length = 50)
    private String category;

    @Column(name = "badge_text", length = 80)
    private String badgeText;

    @Column(name = "highlight_text", length = 120)
    private String highlightText = "TỪ SEN HỒNG BANK";

    @Column(name = "button_text", length = 60)
    private String buttonText;

    @Column(name = "target_route", length = 255)
    private String targetRoute;

    @Column(name = "image_url", columnDefinition = "TEXT")
    private String imageUrl;

    @Column(name = "overlay_opacity", nullable = false)
    private Integer overlayOpacity = 0;

    @Column(name = "overlay_color", length = 20)
    private String overlayColor;

    @Column(name = "text_tone", nullable = false, length = 16)
    private String textTone = "AUTO";

    @Column(name = "is_deleted", nullable = false)
    private boolean deleted = false;

    @Column(name = "deleted_at")
    private Instant deletedAt;

    @Column(name = "created_by", length = 64)
    private String createdBy;

    @Column(name = "updated_by", length = 64)
    private String updatedBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public Promotion() {
    }

    @PrePersist
    void onCreate() {
        if (id == null) {
            id = UUID.randomUUID();
        }
        if (placement == null || placement.isBlank()) {
            placement = "ALL";
        }
        if (displayOrder == null) {
            displayOrder = 0;
        }
        if (highlightText == null || highlightText.isBlank()) {
            highlightText = "TỪ SEN HỒNG BANK";
        }
        if (overlayOpacity == null) {
            overlayOpacity = 0;
        }
        if (textTone == null || textTone.isBlank()) {
            textTone = "AUTO";
        }
        if (rulesJson == null || rulesJson.isBlank()) {
            rulesJson = "{}";
        }
        Instant now = Instant.now();
        if (createdAt == null) {
            createdAt = now;
        }
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        if (rulesJson == null || rulesJson.isBlank()) {
            rulesJson = "{}";
        }
        updatedAt = Instant.now();
    }

    public boolean isCurrentlyValid() {
        Instant now = Instant.now();
        return !deleted && active
                && (startDate == null || !now.isBefore(startDate))
                && (endDate == null || !now.isAfter(endDate));
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public String getType() { return type; }
    public void setType(String type) { this.type = type; }

    public Long getTargetAmount() { return targetAmount; }
    public void setTargetAmount(Long targetAmount) { this.targetAmount = targetAmount; }

    public Long getRewardAmount() { return rewardAmount; }
    public void setRewardAmount(Long rewardAmount) { this.rewardAmount = rewardAmount; }

    public Long getMaxRewardPerUser() { return maxRewardPerUser; }
    public void setMaxRewardPerUser(Long maxRewardPerUser) { this.maxRewardPerUser = maxRewardPerUser; }

    public Long getTotalRewardBudget() { return totalRewardBudget; }
    public void setTotalRewardBudget(Long totalRewardBudget) { this.totalRewardBudget = totalRewardBudget; }

    public Long getRewardClaimed() { return rewardClaimed; }
    public void setRewardClaimed(Long rewardClaimed) { this.rewardClaimed = rewardClaimed; }

    public Integer getParticipantLimit() { return participantLimit; }
    public void setParticipantLimit(Integer participantLimit) { this.participantLimit = participantLimit; }

    public Integer getParticipantsCount() { return participantsCount; }
    public void setParticipantsCount(Integer participantsCount) { this.participantsCount = participantsCount; }

    public Instant getStartDate() { return startDate; }
    public void setStartDate(Instant startDate) { this.startDate = startDate; }

    public Instant getEndDate() { return endDate; }
    public void setEndDate(Instant endDate) { this.endDate = endDate; }

    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }

    public String getRulesJson() { return rulesJson; }
    public void setRulesJson(String rulesJson) { this.rulesJson = rulesJson; }

    public String getPlacement() { return placement; }
    public void setPlacement(String placement) { this.placement = placement; }

    public Integer getDisplayOrder() { return displayOrder; }
    public void setDisplayOrder(Integer displayOrder) { this.displayOrder = displayOrder; }

    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }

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

    public Integer getOverlayOpacity() { return overlayOpacity; }
    public void setOverlayOpacity(Integer overlayOpacity) { this.overlayOpacity = overlayOpacity; }

    public String getOverlayColor() { return overlayColor; }
    public void setOverlayColor(String overlayColor) { this.overlayColor = overlayColor; }

    public String getTextTone() { return textTone; }
    public void setTextTone(String textTone) { this.textTone = textTone; }

    public boolean isDeleted() { return deleted; }
    public void setDeleted(boolean deleted) { this.deleted = deleted; }

    public Instant getDeletedAt() { return deletedAt; }
    public void setDeletedAt(Instant deletedAt) { this.deletedAt = deletedAt; }

    public String getCreatedBy() { return createdBy; }
    public void setCreatedBy(String createdBy) { this.createdBy = createdBy; }

    public String getUpdatedBy() { return updatedBy; }
    public void setUpdatedBy(String updatedBy) { this.updatedBy = updatedBy; }

    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }

    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
