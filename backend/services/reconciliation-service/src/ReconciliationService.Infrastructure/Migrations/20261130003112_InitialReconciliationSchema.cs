using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace ReconciliationService.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class InitialReconciliationSchema : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "external_statement_records",
                columns: table => new
                {
                    id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    batch_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    partner_code = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    business_date = table.Column<DateOnly>(type: "date", nullable: false),
                    external_ref = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    transaction_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    amount_vnd = table.Column<long>(type: "bigint", nullable: false),
                    currency = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    settled_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_external_statement_records", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "internal_transaction_records",
                columns: table => new
                {
                    transaction_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    business_date = table.Column<DateOnly>(type: "date", nullable: false),
                    amount_vnd = table.Column<long>(type: "bigint", nullable: false),
                    currency = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    ledger_posted = table.Column<bool>(type: "boolean", nullable: false),
                    journal_entry_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    source_service = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: false),
                    occurred_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_internal_transaction_records", x => x.transaction_id);
                });

            migrationBuilder.CreateTable(
                name: "processed_events",
                columns: table => new
                {
                    event_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    topic = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    processed_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_processed_events", x => x.event_id);
                });

            migrationBuilder.CreateTable(
                name: "reconciliation_breaks",
                columns: table => new
                {
                    break_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    run_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    business_date = table.Column<DateOnly>(type: "date", nullable: false),
                    partner_code = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    transaction_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    external_ref = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    break_type = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    severity = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    internal_amount_vnd = table.Column<long>(type: "bigint", nullable: true),
                    external_amount_vnd = table.Column<long>(type: "bigint", nullable: true),
                    status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    owner = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    sla_due_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    resolution_note = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    adjustment_dry_run_preview = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    resolved_by = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    resolved_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_reconciliation_breaks", x => x.break_id);
                });

            migrationBuilder.CreateTable(
                name: "reconciliation_runs",
                columns: table => new
                {
                    run_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    business_date = table.Column<DateOnly>(type: "date", nullable: false),
                    partner_code = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    dry_run = table.Column<bool>(type: "boolean", nullable: false),
                    total_internal_count = table.Column<int>(type: "integer", nullable: false),
                    total_external_count = table.Column<int>(type: "integer", nullable: false),
                    matched_count = table.Column<int>(type: "integer", nullable: false),
                    break_count = table.Column<int>(type: "integer", nullable: false),
                    total_matched_amount_vnd = table.Column<long>(type: "bigint", nullable: false),
                    report_sha256 = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    report_json = table.Column<string>(type: "text", nullable: false),
                    report_csv = table.Column<string>(type: "text", nullable: false),
                    executed_by = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    completed_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_reconciliation_runs", x => x.run_id);
                });

            migrationBuilder.CreateTable(
                name: "statement_batches",
                columns: table => new
                {
                    id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    partner_code = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    business_date = table.Column<DateOnly>(type: "date", nullable: false),
                    file_format = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    imported_by = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    record_count = table.Column<int>(type: "integer", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_statement_batches", x => x.id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_external_statement_records_partner_code_business_date_exter~",
                table: "external_statement_records",
                columns: new[] { "partner_code", "business_date", "external_ref" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_external_statement_records_transaction_id",
                table: "external_statement_records",
                column: "transaction_id");

            migrationBuilder.CreateIndex(
                name: "IX_internal_transaction_records_business_date",
                table: "internal_transaction_records",
                column: "business_date");

            migrationBuilder.CreateIndex(
                name: "IX_reconciliation_breaks_run_id",
                table: "reconciliation_breaks",
                column: "run_id");

            migrationBuilder.CreateIndex(
                name: "IX_reconciliation_breaks_status_break_type",
                table: "reconciliation_breaks",
                columns: new[] { "status", "break_type" });

            migrationBuilder.CreateIndex(
                name: "IX_reconciliation_runs_partner_code_business_date_completed_at",
                table: "reconciliation_runs",
                columns: new[] { "partner_code", "business_date", "completed_at" });

            migrationBuilder.CreateIndex(
                name: "IX_statement_batches_partner_code_business_date",
                table: "statement_batches",
                columns: new[] { "partner_code", "business_date" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "external_statement_records");

            migrationBuilder.DropTable(
                name: "internal_transaction_records");

            migrationBuilder.DropTable(
                name: "processed_events");

            migrationBuilder.DropTable(
                name: "reconciliation_breaks");

            migrationBuilder.DropTable(
                name: "reconciliation_runs");

            migrationBuilder.DropTable(
                name: "statement_batches");
        }
    }
}