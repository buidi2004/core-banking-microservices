#!/usr/bin/env python3
"""Clean the Give Me Some Credit dataset (cs-training.csv and cs-test.csv).

Cleaning rules are fitted strictly on cs-training.csv (after removing exact
duplicates and invalid age < 18) and then applied consistently to cs-test.csv
to avoid data leakage.
"""

from __future__ import annotations

import csv
import json
import math
import statistics
from pathlib import Path

DATA_DIR = Path("data/give-me-some-credit")
TRAIN_IN = DATA_DIR / "cs-training.csv"
TEST_IN = DATA_DIR / "cs-test.csv"
TRAIN_OUT = DATA_DIR / "cs-training-clean.csv"
TEST_OUT = DATA_DIR / "cs-test-clean.csv"
REPORT_OUT = DATA_DIR / "cleaning_report.json"

TARGET_COL = "SeriousDlqin2yrs"
PAST_DUE_COLS = [
    "NumberOfTime30-59DaysPastDueNotWorse",
    "NumberOfTime60-89DaysPastDueNotWorse",
    "NumberOfTimes90DaysLate",
]
FEATURE_COLS = [
    "RevolvingUtilizationOfUnsecuredLines",
    "age",
    "NumberOfTime30-59DaysPastDueNotWorse",
    "DebtRatio",
    "MonthlyIncome",
    "NumberOfOpenCreditLinesAndLoans",
    "NumberOfTimes90DaysLate",
    "NumberRealEstateLoansOrLines",
    "NumberOfTime60-89DaysPastDueNotWorse",
    "NumberOfDependents",
]
INDICATOR_COLS = [
    "monthly_income_missing",
    "dependents_missing",
    "is_past_due_sentinel",
]


def is_missing(val: str) -> bool:
    return val is None or val.strip() in ("", "NA", "NaN", "nan", "null")


def quantile(sorted_vals: list[float], q: float) -> float:
    if not sorted_vals:
        raise ValueError("Empty values for quantile")
    pos = (len(sorted_vals) - 1) * q
    lo = math.floor(pos)
    hi = math.ceil(pos)
    if lo == hi:
        return sorted_vals[lo]
    return sorted_vals[lo] + (sorted_vals[hi] - sorted_vals[lo]) * (pos - lo)


def load_csv(path: Path) -> tuple[list[str], list[dict[str, str]]]:
    with path.open(newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        return list(reader.fieldnames or []), list(reader)


def clean_datasets() -> dict:
    _, raw_train = load_csv(TRAIN_IN)
    raw_train_count = len(raw_train)

    # 1. Remove exact duplicates (excluding the leading unnamed row index column)
    seen: set[tuple[str, ...]] = set()
    dedup_train: list[dict[str, str]] = []
    dedup_keys = [TARGET_COL, *FEATURE_COLS]
    duplicates_removed = 0
    for row in raw_train:
        key = tuple(row[c] for c in dedup_keys)
        if key in seen:
            duplicates_removed += 1
            continue
        seen.add(key)
        dedup_train.append(row)

    # 2. Remove invalid age (< 18 or > 110)
    valid_train: list[dict[str, str]] = []
    invalid_age_removed = 0
    for row in dedup_train:
        age = float(row["age"])
        if age < 18 or age > 110:
            invalid_age_removed += 1
            continue
        valid_train.append(row)

    # 3. Fit imputation medians and clipping bounds strictly on valid_train
    income_vals = sorted(
        float(r["MonthlyIncome"]) for r in valid_train if not is_missing(r["MonthlyIncome"])
    )
    dependents_vals = sorted(
        float(r["NumberOfDependents"]) for r in valid_train if not is_missing(r["NumberOfDependents"])
    )
    income_median = statistics.median(income_vals)
    dependents_median = statistics.median(dependents_vals)

    # Normal max (< 96 sentinel) for the 3 past-due count columns
    past_due_caps: dict[str, int] = {}
    for col in PAST_DUE_COLS:
        normal_vals = [int(float(r[col])) for r in valid_train if float(r[col]) < 96]
        past_due_caps[col] = max(normal_vals)

    # Upper quantile bounds (p99.5) for heavy-tailed continuous/count features
    util_vals = sorted(float(r["RevolvingUtilizationOfUnsecuredLines"]) for r in valid_train)
    debt_vals = sorted(float(r["DebtRatio"]) for r in valid_train)
    open_lines_vals = sorted(float(r["NumberOfOpenCreditLinesAndLoans"]) for r in valid_train)
    re_loans_vals = sorted(float(r["NumberRealEstateLoansOrLines"]) for r in valid_train)

    clip_bounds = {
        "RevolvingUtilizationOfUnsecuredLines": (0.0, round(quantile(util_vals, 0.995), 6)),
        "DebtRatio": (0.0, round(quantile(debt_vals, 0.995), 6)),
        "MonthlyIncome": (0.0, round(quantile(income_vals, 0.995), 2)),
        "NumberOfOpenCreditLinesAndLoans": (0.0, round(quantile(open_lines_vals, 0.999), 0)),
        "NumberRealEstateLoansOrLines": (0.0, round(quantile(re_loans_vals, 0.999), 0)),
        "NumberOfDependents": (0.0, 10.0),
    }

    def transform_rows(
        rows: list[dict[str, str]],
        include_target: bool,
        include_id: bool,
    ) -> tuple[list[dict[str, object]], dict[str, int]]:
        stats = {
            "monthly_income_imputed": 0,
            "dependents_imputed": 0,
            "past_due_sentinels_capped": 0,
            "outliers_clipped": 0,
        }
        cleaned: list[dict[str, object]] = []
        for row in rows:
            out: dict[str, object] = {}
            if include_id:
                out["Id"] = int(row[""])
            if include_target:
                out[TARGET_COL] = int(row[TARGET_COL])

            inc_missing = is_missing(row["MonthlyIncome"])
            dep_missing = is_missing(row["NumberOfDependents"])
            if inc_missing:
                stats["monthly_income_imputed"] += 1
            if dep_missing:
                stats["dependents_imputed"] += 1

            sentinel_hit = any(float(row[c]) >= 96 for c in PAST_DUE_COLS)
            if sentinel_hit:
                stats["past_due_sentinels_capped"] += 1

            for col in FEATURE_COLS:
                if col == "MonthlyIncome":
                    val = income_median if inc_missing else float(row[col])
                elif col == "NumberOfDependents":
                    val = dependents_median if dep_missing else float(row[col])
                elif col in PAST_DUE_COLS:
                    raw_val = int(round(float(row[col])))
                    val = float(past_due_caps[col] if raw_val >= 96 else max(0, raw_val))
                else:
                    val = float(row[col])

                if col in clip_bounds:
                    lo, hi = clip_bounds[col]
                    if val < lo:
                        val = lo
                        stats["outliers_clipped"] += 1
                    elif val > hi:
                        val = hi
                        stats["outliers_clipped"] += 1

                if col in (
                    "age",
                    *PAST_DUE_COLS,
                    "NumberOfOpenCreditLinesAndLoans",
                    "NumberRealEstateLoansOrLines",
                    "NumberOfDependents",
                ):
                    out[col] = int(round(val))
                else:
                    out[col] = round(val, 6)

            out["monthly_income_missing"] = int(inc_missing)
            out["dependents_missing"] = int(dep_missing)
            out["is_past_due_sentinel"] = int(sentinel_hit)
            cleaned.append(out)
        return cleaned, stats

    cleaned_train, train_stats = transform_rows(valid_train, include_target=True, include_id=False)
    train_cols = [TARGET_COL, *FEATURE_COLS, *INDICATOR_COLS]
    write_csv(TRAIN_OUT, train_cols, cleaned_train)

    _, raw_test = load_csv(TEST_IN)
    cleaned_test, test_stats = transform_rows(raw_test, include_target=False, include_id=True)
    test_cols = ["Id", *FEATURE_COLS, *INDICATOR_COLS]
    write_csv(TEST_OUT, test_cols, cleaned_test)

    target_ones = sum(int(r[TARGET_COL]) for r in cleaned_train)
    report = {
        "train": {
            "raw_rows": raw_train_count,
            "duplicates_removed": duplicates_removed,
            "invalid_age_removed": invalid_age_removed,
            "clean_rows": len(cleaned_train),
            "default_positive_count": target_ones,
            "default_rate_pct": round(target_ones * 100.0 / len(cleaned_train), 4),
            "transformations": train_stats,
        },
        "test": {
            "raw_rows": len(raw_test),
            "clean_rows": len(cleaned_test),
            "transformations": test_stats,
        },
        "fitted_parameters": {
            "income_median": income_median,
            "dependents_median": dependents_median,
            "past_due_sentinel_caps": past_due_caps,
            "clip_bounds": clip_bounds,
        },
        "outputs": {
            "train_clean": str(TRAIN_OUT),
            "test_clean": str(TEST_OUT),
        },
    }
    REPORT_OUT.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return report


def write_csv(path: Path, fieldnames: list[str], rows: list[dict[str, object]]) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    summary = clean_datasets()
    print(json.dumps(summary, indent=2, ensure_ascii=False))
