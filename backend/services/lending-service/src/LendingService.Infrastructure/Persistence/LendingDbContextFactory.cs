using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace LendingService.Infrastructure.Persistence;

public sealed class LendingDbContextFactory : IDesignTimeDbContextFactory<LendingDbContext>
{
    public LendingDbContext CreateDbContext(string[] args)
    {
        var opts = new DbContextOptionsBuilder<LendingDbContext>()
            .UseNpgsql("Host=localhost;Port=5439;Database=ewallet_lending_db;Username=lending_db_user;Password=LendingDb#Secure2026!")
            .Options;
        return new LendingDbContext(opts);
    }
}