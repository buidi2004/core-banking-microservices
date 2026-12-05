FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY Directory.Build.props BannedSymbols.txt ./
COPY src/ReconciliationService.Domain/ReconciliationService.Domain.csproj src/ReconciliationService.Domain/
COPY src/ReconciliationService.Application/ReconciliationService.Application.csproj src/ReconciliationService.Application/
COPY src/ReconciliationService.Infrastructure/ReconciliationService.Infrastructure.csproj src/ReconciliationService.Infrastructure/
COPY src/ReconciliationService.Api/ReconciliationService.Api.csproj src/ReconciliationService.Api/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore src/ReconciliationService.Api/ReconciliationService.Api.csproj

COPY src/ src/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish src/ReconciliationService.Api/ReconciliationService.Api.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:9.0
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /app/publish .
USER app
EXPOSE 8088
ENTRYPOINT ["dotnet", "ReconciliationService.Api.dll"]
