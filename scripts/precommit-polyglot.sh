#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

RUN_ALL=false
if [[ "${1:-}" == "--all" ]]; then
  RUN_ALL=true
fi

echo "==> [1/4] Validating contracts/ (buf lint + schemas + testdata + golden)..."
(cd contracts && buf lint)
python3 contracts/scripts/validate_contracts.py

CHANGED_FILES=""
if [[ "$RUN_ALL" == false ]] && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  CHANGED_FILES="$(git diff --name-only HEAD 2>/dev/null || true)"
  UNTRACKED="$(git ls-files --others --exclude-standard 2>/dev/null || true)"
  CHANGED_FILES="$(printf '%s\n%s\n' "$CHANGED_FILES" "$UNTRACKED" | sort -u)"
fi

echo "==> [2/4] Checking Go services (if present)..."
for gomod in backend/services/*-service/go.mod; do
  [[ -e "$gomod" ]] || continue
  svc_dir="$(dirname "$gomod")"
  if [[ "$RUN_ALL" == true ]] || echo "$CHANGED_FILES" | grep -q "^${svc_dir}/" || echo "$CHANGED_FILES" | grep -q "^contracts/"; then
    echo " -> Go checks in $svc_dir"
    unformatted="$(gofmt -l "$svc_dir")"
    if [[ -n "$unformatted" ]]; then
      echo "Unformatted Go files:" >&2
      echo "$unformatted" >&2
      exit 1
    fi
    (cd "$svc_dir" && go vet ./... && go test -race -cover ./...)
  fi
done

echo "==> [3/4] Checking .NET/C# services (if present)..."
for sln in backend/services/*-service/*.sln; do
  [[ -e "$sln" ]] || continue
  svc_dir="$(dirname "$sln")"
  if [[ "$RUN_ALL" == true ]] || echo "$CHANGED_FILES" | grep -q "^${svc_dir}/" || echo "$CHANGED_FILES" | grep -q "^contracts/"; then
    echo " -> .NET checks in $svc_dir"
    (cd "$svc_dir" && dotnet restore && dotnet format --verify-no-changes && dotnet build --no-restore -p:TreatWarningsAsErrors=true && dotnet test --no-build --nologo)
  fi
done

echo "==> [4/4] Checking touched Java modules..."
JAVA_MODULES=()
for mod in common-library services/api-gateway services/identity-service services/wallet-service services/payment-service services/ledger-service services/notification-service; do
  if [[ "$RUN_ALL" == true ]] || echo "$CHANGED_FILES" | grep -q "^backend/${mod}/" || echo "$CHANGED_FILES" | grep -q "^contracts/"; then
    JAVA_MODULES+=("$mod")
  fi
done

if [[ ${#JAVA_MODULES[@]} -gt 0 ]]; then
  MODULE_LIST="$(IFS=,; echo "${JAVA_MODULES[*]}")"
  TEST_FILTER='!*IT,!*IntegrationTest,!*E2eTest'
  if [[ "$RUN_ALL" == true ]]; then
    TEST_FILTER='!*IT'
  fi
  echo " -> mvn test -pl $MODULE_LIST -Dtest=$TEST_FILTER"
  (cd backend && mvn test -pl "$MODULE_LIST" -Dtest="$TEST_FILTER" -DfailIfNoTests=false)
else
  echo " -> No Java module changes detected; skipping mvn test."
fi

echo "Pre-commit polyglot checks passed."
