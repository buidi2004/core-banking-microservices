using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace ReconciliationService.Infrastructure.Persistence;

public sealed class ReconciliationDbContextFactory : IDesignTimeDbContextFactory<ReconciliationDbContext>
{
    public ReconciliationDbContext CreateDbContext(string[] args)
    {
        var opts = new DbContextOptionsBuilder<ReconciliationDbContext>()
            .UseNpgsql("Host=localhost;Port=5439;Database=ewallet_reconciliation_db;Username=reconciliation_db_user;Password=ReconDb#Secure2026!")
            .Options;
        return new ReconciliationDbContext(opts);
    }
}