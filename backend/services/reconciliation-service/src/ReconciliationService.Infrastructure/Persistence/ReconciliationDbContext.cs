using Microsoft.EntityFrameworkCore;
using ReconciliationService.Domain;

namespace ReconciliationService.Infrastructure.Persistence;

public sealed class ReconciliationDbContext(DbContextOptions<ReconciliationDbContext> options) : DbContext(options)
{
    public DbSet<StatementBatchEntity> StatementBatches => Set<StatementBatchEntity>();
    public DbSet<ExternalStatementRecordEntity> ExternalStatementRecords => Set<ExternalStatementRecordEntity>();
    public DbSet<InternalTransactionRecordEntity> InternalTransactionRecords => Set<InternalTransactionRecordEntity>();
    public DbSet<ReconciliationRunEntity> ReconciliationRuns => Set<ReconciliationRunEntity>();
    public DbSet<ReconciliationBreakEntity> ReconciliationBreaks => Set<ReconciliationBreakEntity>();
    public DbSet<ProcessedEventEntity> ProcessedEvents => Set<ProcessedEventEntity>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<StatementBatchEntity>(e =>
        {
            e.ToTable("statement_batches");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasColumnName("id").HasMaxLength(64);
            e.Property(x => x.PartnerCode).HasColumnName("partner_code").HasMaxLength(40).IsRequired();
            e.Property(x => x.BusinessDate).HasColumnName("business_date").IsRequired();
            e.Property(x => x.FileFormat).HasColumnName("file_format").HasMaxLength(20).IsRequired();
            e.Property(x => x.ImportedBy).HasColumnName("imported_by").HasMaxLength(80).IsRequired();
            e.Property(x => x.RecordCount).HasColumnName("record_count").IsRequired();
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.HasIndex(x => new { x.PartnerCode, x.BusinessDate });
        });

        modelBuilder.Entity<ExternalStatementRecordEntity>(e =>
        {
            e.ToTable("external_statement_records");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasColumnName("id").HasMaxLength(64);
            e.Property(x => x.BatchId).HasColumnName("batch_id").HasMaxLength(64).IsRequired();
            e.Property(x => x.PartnerCode).HasColumnName("partner_code").HasMaxLength(40).IsRequired();
            e.Property(x => x.BusinessDate).HasColumnName("business_date").IsRequired();
            e.Property(x => x.ExternalRef).HasColumnName("external_ref").HasMaxLength(120).IsRequired();
            e.Property(x => x.TransactionId).HasColumnName("transaction_id").HasMaxLength(120).IsRequired();
            e.Property(x => x.AmountVnd).HasColumnName("amount_vnd").IsRequired();
            e.Property(x => x.Currency).HasColumnName("currency").HasMaxLength(10).IsRequired();
            e.Property(x => x.Status).HasColumnName("status").HasMaxLength(32).IsRequired();
            e.Property(x => x.SettledAt).HasColumnName("settled_at").IsRequired();
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.HasIndex(x => new { x.PartnerCode, x.BusinessDate, x.ExternalRef }).IsUnique();
            e.HasIndex(x => x.TransactionId);
        });

        modelBuilder.Entity<InternalTransactionRecordEntity>(e =>
        {
            e.ToTable("internal_transaction_records");
            e.HasKey(x => x.TransactionId);
            e.Property(x => x.TransactionId).HasColumnName("transaction_id").HasMaxLength(120);
            e.Property(x => x.BusinessDate).HasColumnName("business_date").IsRequired();
            e.Property(x => x.AmountVnd).HasColumnName("amount_vnd").IsRequired();
            e.Property(x => x.Currency).HasColumnName("currency").HasMaxLength(10).IsRequired();
            e.Property(x => x.Status).HasColumnName("status").HasMaxLength(32).IsRequired();
            e.Property(x => x.LedgerPosted).HasColumnName("ledger_posted").IsRequired();
            e.Property(x => x.JournalEntryId).HasColumnName("journal_entry_id").HasMaxLength(120);
            e.Property(x => x.SourceService).HasColumnName("source_service").HasMaxLength(50).IsRequired();
            e.Property(x => x.OccurredAt).HasColumnName("occurred_at").IsRequired();
            e.Property(x => x.UpdatedAt).HasColumnName("updated_at").IsRequired();
            e.HasIndex(x => x.BusinessDate);
        });

        modelBuilder.Entity<ReconciliationRunEntity>(e =>
        {
            e.ToTable("reconciliation_runs");
            e.HasKey(x => x.RunId);
            e.Property(x => x.RunId).HasColumnName("run_id").HasMaxLength(64);
            e.Property(x => x.BusinessDate).HasColumnName("business_date").IsRequired();
            e.Property(x => x.PartnerCode).HasColumnName("partner_code").HasMaxLength(40).IsRequired();
            e.Property(x => x.DryRun).HasColumnName("dry_run").IsRequired();
            e.Property(x => x.TotalInternalCount).HasColumnName("total_internal_count").IsRequired();
            e.Property(x => x.TotalExternalCount).HasColumnName("total_external_count").IsRequired();
            e.Property(x => x.MatchedCount).HasColumnName("matched_count").IsRequired();
            e.Property(x => x.BreakCount).HasColumnName("break_count").IsRequired();
            e.Property(x => x.TotalMatchedAmountVnd).HasColumnName("total_matched_amount_vnd").IsRequired();
            e.Property(x => x.ReportSha256).HasColumnName("report_sha256").HasMaxLength(64).IsRequired();
            e.Property(x => x.ReportJson).HasColumnName("report_json").IsRequired();
            e.Property(x => x.ReportCsv).HasColumnName("report_csv").IsRequired();
            e.Property(x => x.ExecutedBy).HasColumnName("executed_by").HasMaxLength(80).IsRequired();
            e.Property(x => x.CompletedAt).HasColumnName("completed_at").IsRequired();
            e.HasIndex(x => new { x.PartnerCode, x.BusinessDate, x.CompletedAt });
        });

        modelBuilder.Entity<ReconciliationBreakEntity>(e =>
        {
            e.ToTable("reconciliation_breaks");
            e.HasKey(x => x.BreakId);
            e.Property(x => x.BreakId).HasColumnName("break_id").HasMaxLength(64);
            e.Property(x => x.RunId).HasColumnName("run_id").HasMaxLength(64).IsRequired();
            e.Property(x => x.BusinessDate).HasColumnName("business_date").IsRequired();
            e.Property(x => x.PartnerCode).HasColumnName("partner_code").HasMaxLength(40).IsRequired();
            e.Property(x => x.TransactionId).HasColumnName("transaction_id").HasMaxLength(120);
            e.Property(x => x.ExternalRef).HasColumnName("external_ref").HasMaxLength(120);
            e.Property(x => x.BreakType).HasColumnName("break_type").HasConversion<string>().HasMaxLength(40).IsRequired();
            e.Property(x => x.Severity).HasColumnName("severity").HasConversion<string>().HasMaxLength(20).IsRequired();
            e.Property(x => x.InternalAmountVnd).HasColumnName("internal_amount_vnd");
            e.Property(x => x.ExternalAmountVnd).HasColumnName("external_amount_vnd");
            e.Property(x => x.Status).HasColumnName("status").HasConversion<string>().HasMaxLength(20).IsRequired();
            e.Property(x => x.Owner).HasColumnName("owner").HasMaxLength(80);
            e.Property(x => x.SlaDueAt).HasColumnName("sla_due_at").IsRequired();
            e.Property(x => x.ResolutionNote).HasColumnName("resolution_note").HasMaxLength(500);
            e.Property(x => x.AdjustmentDryRunPreview).HasColumnName("adjustment_dry_run_preview").HasMaxLength(500);
            e.Property(x => x.ResolvedBy).HasColumnName("resolved_by").HasMaxLength(80);
            e.Property(x => x.ResolvedAt).HasColumnName("resolved_at");
            e.Property(x => x.CreatedAt).HasColumnName("created_at").IsRequired();
            e.Property(x => x.UpdatedAt).HasColumnName("updated_at").IsRequired();
            e.HasIndex(x => new { x.Status, x.BreakType });
            e.HasIndex(x => x.RunId);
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