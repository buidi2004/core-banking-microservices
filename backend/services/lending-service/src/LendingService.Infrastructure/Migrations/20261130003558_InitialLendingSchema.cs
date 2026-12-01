using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace LendingService.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class InitialLendingSchema : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "loan_accrual_logs",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    loan_contract_id = table.Column<Guid>(type: "uuid", nullable: false),
                    accrual_date = table.Column<DateOnly>(type: "date", nullable: false),
                    interest_accrued_vnd = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    penalty_accrued_vnd = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_loan_accrual_logs", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "loan_contracts",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    user_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    wallet_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    contract_number = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    product_type = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: false),
                    product_name = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    principal_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    annual_interest_rate = table.Column<decimal>(type: "numeric(5,2)", precision: 5, scale: 2, nullable: false),
                    term_months = table.Column<int>(type: "integer", nullable: false),
                    total_interest = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    total_repayment = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    remaining_principal = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    monthly_payment = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    purpose = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: true),
                    status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    approved_by = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: true),
                    approved_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    reject_reason = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: true),
                    disbursed_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    first_due_date = table.Column<DateOnly>(type: "date", nullable: true),
                    cic_group = table.Column<int>(type: "integer", nullable: false),
                    cic_group_name = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                    overdue_days = table.Column<int>(type: "integer", nullable: false),
                    risk_provision_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    accrued_interest = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    late_penalty_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    disbursement_tx_id = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    payment_confirmation_status = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_loan_contracts", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "loan_idempotency_records",
                columns: table => new
                {
                    idempotency_key = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: false),
                    operation = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                    response_json = table.Column<string>(type: "text", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_loan_idempotency_records", x => x.idempotency_key);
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
                name: "loan_schedule_items",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    loan_contract_id = table.Column<Guid>(type: "uuid", nullable: false),
                    term_number = table.Column<int>(type: "integer", nullable: false),
                    due_date = table.Column<DateOnly>(type: "date", nullable: false),
                    principal_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    interest_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    total_amount = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    remaining_balance = table.Column<decimal>(type: "numeric(19,2)", precision: 19, scale: 2, nullable: false),
                    status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    paid_date = table.Column<DateOnly>(type: "date", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_loan_schedule_items", x => x.id);
                    table.ForeignKey(
                        name: "FK_loan_schedule_items_loan_contracts_loan_contract_id",
                        column: x => x.loan_contract_id,
                        principalTable: "loan_contracts",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_loan_accrual_logs_loan_contract_id_accrual_date",
                table: "loan_accrual_logs",
                columns: new[] { "loan_contract_id", "accrual_date" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_loan_contracts_cic_group",
                table: "loan_contracts",
                column: "cic_group");

            migrationBuilder.CreateIndex(
                name: "IX_loan_contracts_contract_number",
                table: "loan_contracts",
                column: "contract_number",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_loan_contracts_disbursement_tx_id",
                table: "loan_contracts",
                column: "disbursement_tx_id");

            migrationBuilder.CreateIndex(
                name: "IX_loan_contracts_status",
                table: "loan_contracts",
                column: "status");

            migrationBuilder.CreateIndex(
                name: "IX_loan_contracts_user_id",
                table: "loan_contracts",
                column: "user_id");

            migrationBuilder.CreateIndex(
                name: "IX_loan_schedule_items_due_date",
                table: "loan_schedule_items",
                column: "due_date");

            migrationBuilder.CreateIndex(
                name: "IX_loan_schedule_items_loan_contract_id_term_number",
                table: "loan_schedule_items",
                columns: new[] { "loan_contract_id", "term_number" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "loan_accrual_logs");

            migrationBuilder.DropTable(
                name: "loan_idempotency_records");

            migrationBuilder.DropTable(
                name: "loan_schedule_items");

            migrationBuilder.DropTable(
                name: "processed_events");

            migrationBuilder.DropTable(
                name: "loan_contracts");
        }
    }
}