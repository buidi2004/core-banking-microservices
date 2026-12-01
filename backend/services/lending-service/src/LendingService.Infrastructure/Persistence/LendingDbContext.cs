using LendingService.Domain;
using Microsoft.EntityFrameworkCore;

namespace LendingService.Infrastructure.Persistence;

public sealed class LendingDbContext(DbContextOptions<LendingDbContext> options) : DbContext(options)
{
    public DbSet<LoanContractEntity> LoanContracts => Set<LoanContractEntity>();
    public DbSet<LoanScheduleItemEntity> LoanScheduleItems => Set<LoanScheduleItemEntity>();
    public DbSet<LoanIdempotencyRecordEntity> LoanIdempotencyRecords => Set<LoanIdempotencyRecordEntity>();
    public DbSet<LoanAccrualLogEntity> LoanAccrualLogs => Set<LoanAccrualLogEntity>();
    public DbSet<ProcessedEventEntity> ProcessedEvents => Set<ProcessedEventEntity>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<LoanContractEntity>(e =>
        {
            e.ToTable("loan_contracts");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasColumnName("id");
            e.Property(x => x.UserId).HasColumnName("user_id").HasMaxLength(64).IsRequired();
            e.Property(x => x.WalletId).HasColumnName("wallet_id").HasMaxLength(64).IsRequired();
            e.Property(x => x.ContractNumber).HasColumnName("contract_number").HasMaxLength(64).IsRequired();
            e.Property(x => x.ProductType).HasColumnName("product_type").HasMaxLength(50).IsRequired();
            e.Property(x => x.ProductName).HasColumnName("product_name").HasMaxLength(120).IsRequired();
            e.Property(x => x.PrincipalAmount).HasColumnName("principal_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.AnnualInterestRate).HasColumnName("annual_interest_rate").HasPrecision(5, 2).IsRequired();
            e.Property(x => x.TermMonths).HasColumnName("term_months").IsRequired();
            e.Property(x => x.TotalInterest).HasColumnName("total_interest").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.TotalRepayment).HasColumnName("total_repayment").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.RemainingPrincipal).HasColumnName("remaining_principal").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.MonthlyPayment).HasColumnName("monthly_payment").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.Purpose).HasColumnName("purpose").HasMaxLength(255);
            e.Property(x => x.Status).HasColumnName("status").HasMaxLength(32).IsRequired();
            e.Property(x => x.ApprovedBy).HasColumnName("approved_by").HasMaxLength(80);
            e.Property(x => x.ApprovedAt).HasColumnName("approved_at");
            e.Property(x => x.RejectReason).HasColumnName("reject_reason").HasMaxLength(255);
            e.Property(x => x.DisbursedAt).HasColumnName("disbursed_at");
            e.Property(x => x.FirstDueDate).HasColumnName("first_due_date");
            e.Property(x => x.CicGroup).HasColumnName("cic_group").IsRequired();
            e.Property(x => x.CicGroupName).HasColumnName("cic_group_name").HasMaxLength(120).IsRequired();
            e.Property(x => x.OverdueDays).HasColumnName("overdue_days").IsRequired();
            e.Property(x => x.RiskProvisionAmount).HasColumnName("risk_provision_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.AccruedInterest).HasColumnName("accrued_interest").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.LatePenaltyAmount).HasColumnName("late_penalty_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.DisbursementTxId).HasColumnName("disbursement_tx_id").HasMaxLength(120);
            e.Property(x => x.PaymentConfirmationStatus).HasColumnName("payment_confirmation_status").HasMaxLength(40);
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.Property(x => x.UpdatedAt).HasColumnName("updated_at").IsRequired();

            e.HasIndex(x => x.ContractNumber).IsUnique();
            e.HasIndex(x => x.UserId);
            e.HasIndex(x => x.Status);
            e.HasIndex(x => x.CicGroup);
            e.HasIndex(x => x.DisbursementTxId);

            e.HasMany(x => x.ScheduleItems)
                .WithOne()
                .HasForeignKey(s => s.LoanContractId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<LoanScheduleItemEntity>(e =>
        {
            e.ToTable("loan_schedule_items");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasColumnName("id");
            e.Property(x => x.LoanContractId).HasColumnName("loan_contract_id").IsRequired();
            e.Property(x => x.TermNumber).HasColumnName("term_number").IsRequired();
            e.Property(x => x.DueDate).HasColumnName("due_date").IsRequired();
            e.Property(x => x.PrincipalAmount).HasColumnName("principal_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.InterestAmount).HasColumnName("interest_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.TotalAmount).HasColumnName("total_amount").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.RemainingBalance).HasColumnName("remaining_balance").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.Status).HasColumnName("status").HasMaxLength(20).IsRequired();
            e.Property(x => x.PaidDate).HasColumnName("paid_date");
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.Property(x => x.UpdatedAt).HasColumnName("updated_at").IsRequired();

            e.HasIndex(x => new { x.LoanContractId, x.TermNumber }).IsUnique();
            e.HasIndex(x => x.DueDate);
        });

        modelBuilder.Entity<LoanIdempotencyRecordEntity>(e =>
        {
            e.ToTable("loan_idempotency_records");
            e.HasKey(x => x.IdempotencyKey);
            e.Property(x => x.IdempotencyKey).HasColumnName("idempotency_key").HasMaxLength(160);
            e.Property(x => x.Operation).HasColumnName("operation").HasMaxLength(40).IsRequired();
            e.Property(x => x.ResponseJson).HasColumnName("response_json").IsRequired();
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
        });

        modelBuilder.Entity<LoanAccrualLogEntity>(e =>
        {
            e.ToTable("loan_accrual_logs");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasColumnName("id");
            e.Property(x => x.LoanContractId).HasColumnName("loan_contract_id").IsRequired();
            e.Property(x => x.AccrualDate).HasColumnName("accrual_date").IsRequired();
            e.Property(x => x.InterestAccruedVnd).HasColumnName("interest_accrued_vnd").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.PenaltyAccruedVnd).HasColumnName("penalty_accrued_vnd").HasPrecision(19, 2).IsRequired();
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.HasIndex(x => new { x.LoanContractId, x.AccrualDate }).IsUnique();
        });

        modelBuilder.Entity<ProcessedEventEntity>(e =>
        {
            e.ToTable("processed_events");
            e.HasKey(x => x.EventId);
            e.Property(x => x.EventId).HasColumnName("event_id").HasMaxLength(120);
            e.Property(x => x.Topic).HasColumnName("topic").HasMaxLength(120).IsRequired();
            e.Property(x => x.ProcessedAt).HasColumnName("processed_at").IsRequired();
        });
    }
}