FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY Directory.Build.props BannedSymbols.txt ./
COPY src/LendingService.Domain/LendingService.Domain.csproj src/LendingService.Domain/
COPY src/LendingService.Application/LendingService.Application.csproj src/LendingService.Application/
COPY src/LendingService.Infrastructure/LendingService.Infrastructure.csproj src/LendingService.Infrastructure/
COPY src/LendingService.Api/LendingService.Api.csproj src/LendingService.Api/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore src/LendingService.Api/LendingService.Api.csproj

COPY src/ src/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish src/LendingService.Api/LendingService.Api.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:9.0
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /app/publish .
USER app
EXPOSE 8089
ENTRYPOINT ["dotnet", "LendingService.Api.dll"]
