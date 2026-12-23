"""Validate the SQL, dashboard, and executive reporting artifacts."""

from __future__ import annotations

import csv
import re
from pathlib import Path

from PIL import Image
from pypdf import PdfReader


ROOT = Path(__file__).resolve().parents[1]


def csv_rows(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def words(number: float, spec: str) -> str:
    """Format a number the way the documents write it, with minus as a word."""
    text = format(abs(number), spec)
    return f"minus {text}" if number < 0 and float(text.replace(",", "")) else text


def interval(row: dict[str, str], spec: str) -> str:
    return f'{words(float(row["ci_low"]), spec)} to {words(float(row["ci_high"]), spec)}'


def check_document_numbers() -> None:
    """Compare the numbers written in README.md and REPORT.md with the generated tables."""
    processed = ROOT / "data" / "processed"
    report = (ROOT / "docs" / "REPORT.md").read_text(encoding="utf-8")
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    report_text, readme_text = " ".join(report.split()), " ".join(readme.split())

    metrics = {row["metric"]: row for row in csv_rows(processed / "summary_participant_metrics.csv")}
    steps = metrics["Average daily steps"]
    steps_mean = words(float(steps["estimate"]), ",.0f")
    assert f"{steps_mean} daily steps" in report_text
    assert f"**{steps_mean}**" in readme_text
    for text in (report_text, readme_text):
        assert interval(steps, ",.0f") in text
    sedentary = metrics["Sedentary hours on days with a sleep record"]
    assert f'average {words(float(sedentary["estimate"]), ".1f")} sedentary hours' in report_text
    assert interval(sedentary, ".1f") in report_text
    sleep_share = metrics["Share of days with sleep logs"]
    share_text = f'{100 * float(sleep_share["estimate"]):.1f}%'
    low, high = (100 * float(sleep_share[side]) for side in ("ci_low", "ci_high"))
    assert f"{share_text}, with a wide interval from {low:.1f}% to {high:.1f}%" in report_text

    for row in csv_rows(processed / "sql_day_status.csv"):
        table_line = rf'\| {row["day_status"].split(",")[0]}[^|]*\| {row["days"]} \|'
        if row["day_status"].startswith("Last day"):
            table_line = rf'\| Last recorded day[^|]*\| {row["days"]} \|'
        assert re.search(table_line, report), row["day_status"]

    for row in csv_rows(processed / "summary_weekday_differences.csv"):
        table_line = (
            f'| {row["compared_with"]} | {words(float(row["avg_difference_steps"]), ",.0f")} '
            f'| {interval(row, ",.0f")} | {row["participants_higher"]} of {row["participants"]} |'
        )
        assert table_line in report, table_line

    top = csv_rows(processed / "summary_weekday_differences.csv")[0]
    assert (
        f'{float(top["avg_difference_steps"]):,.0f} more steps on {top["highest_day"]} than on '
        f'{top["compared_with"]} ({interval(top, ",.0f")})'
    ) in readme_text

    first_rule, *_, full_rule = csv_rows(processed / "summary_day_rule_comparison.csv")
    assert (
        f'| {first_rule["days"]} days, {float(first_rule["avg_steps"]):,.0f} steps '
        f'| {full_rule["days"]} full days, {float(full_rule["avg_steps"]):,.0f} steps |'
    ) in readme
    assert (
        f'| {first_rule["participants_25_plus_days"]} of {first_rule["participants"]} '
        f'| {full_rule["participants_25_plus_days"]} of {full_rule["participants"]} |'
    ) in readme

    for row in csv_rows(processed / "summary_sleep_association.csv"):
        table_line = (
            f'| {row["sleep_night"].removeprefix("Night ").capitalize()} '
            f'| {row["estimand"].removesuffix(" association")} '
            f'| {words(float(row["estimate_hours_per_1000_steps"]), ".3f")} '
            f'| {interval(row, ".3f")} | {row["participants"]} |'
        )
        assert table_line in report, table_line

    for row in csv_rows(processed / "summary_estimand_sensitivity.csv")[:2]:
        spec = ",.0f" if row["metric"] == "Average daily steps" else ".2f"
        table_line = " | ".join(
            words(float(row[column]), spec)
            for column in ("observation_weighted", "participant_weighted", "difference")
        )
        assert f'| {row["metric"]} | {table_line} |' in report, table_line

    experiments = csv_rows(processed / "product_experiments.csv")
    assert len(experiments) == 3
    for row in experiments:
        fields = ("title", "hypothesis", "intervention", "primary_metric", "guardrail")
        assert "| " + " | ".join(row[field] for field in fields) + " |" in report, row["title"]


def main() -> None:
    sql_files = sorted((ROOT / "sql").glob("*.sql"))
    assert len(sql_files) == 7
    sql_text = "\n".join(path.read_text(encoding="utf-8") for path in sql_files).lower()
    for construct in ["row_number() over", "inner join", "with typed as", "create or replace view"]:
        assert construct in sql_text, construct

    quality = csv_rows(ROOT / "data" / "processed" / "sql_quality_checks.csv")
    assert len(quality) == 16
    assert all(row["passed"].lower() == "true" for row in quality)

    sql_kpis = csv_rows(ROOT / "data" / "processed" / "sql_participant_kpis.csv")
    assert len(sql_kpis) == 33
    sql_steps = sum(float(row["avg_steps"]) for row in sql_kpis) / len(sql_kpis)
    r_metrics = csv_rows(ROOT / "data" / "processed" / "summary_participant_metrics.csv")
    r_steps = float(next(row for row in r_metrics if row["metric"] == "Average daily steps")["estimate"])
    assert abs(sql_steps - r_steps) < 0.0001

    powerbi_dir = ROOT / "powerbi" / "data"
    expected_tables = {
        "participant_summary.csv": 33,
        "executive_kpis.csv": 4,
        "weekday_activity.csv": 7,
        "hourly_activity.csv": 24,
        "coverage.csv": 4,
        "engagement_segments.csv": 3,
        "evidence.csv": 6,
        "sensitivity.csv": 3,
        "data_quality.csv": 16,
        "dim_weekday.csv": 7,
        "dim_hour.csv": 24,
        "participant_weekday.csv": 226,
        "participant_hour.csv": 792,
        "day_status.csv": 4,
        "business_rules.csv": 8,
        "weekday_differences.csv": 6,
        "product_experiments.csv": 3,
    }
    assert {path.name for path in powerbi_dir.glob("*.csv")} == set(expected_tables)
    for filename, expected_rows in expected_tables.items():
        assert len(csv_rows(powerbi_dir / filename)) == expected_rows, filename

    # The person level tables must lead to the same averages as the published summaries.
    for person_table, summary_table, key in [
        ("participant_weekday.csv", "weekday_activity.csv", "iso_day_number"),
        ("participant_hour.csv", "hourly_activity.csv", "hour_of_day"),
    ]:
        people = csv_rows(powerbi_dir / person_table)
        for row in csv_rows(powerbi_dir / summary_table):
            values = [float(person["avg_steps"]) for person in people if person[key] == row[key]]
            assert abs(sum(values) / len(values) - float(row["participant_weighted_steps"])) < 0.0001

    # Source identifiers are ten digit numbers. Committed tables use project labels.
    for path in [*powerbi_dir.glob("*.csv"), *(ROOT / "data" / "processed").glob("*.csv")]:
        assert not re.search(r"(?<![\d.])\d{10}(?![\d.])", path.read_text(encoding="utf-8")), path.name

    check_document_numbers()

    dashboard = (ROOT / "powerbi" / "dashboard.html").read_text(encoding="utf-8")
    for page in ["Executive Overview", "Usage Patterns", "Data Quality and Evidence"]:
        assert page in dashboard
    assert "ALL CHECKS PASS" in dashboard
    assert "https://" not in dashboard

    # Each hour bar must be as tall as its value, so only the peak hour reaches 100 percent.
    first_chart = dashboard.split('<div class="hours">')[1].split("</section>")[0]
    heights = [float(value) for value in re.findall(r'class="hour-bar"><i style="height:([\d.]+)%', first_chart)]
    assert len(heights) == 24 and heights.count(100.0) == 1

    experiments = csv_rows(powerbi_dir / "product_experiments.csv")
    assert all(row["title"] in dashboard for row in experiments)

    preview = ROOT / "powerbi" / "dashboard-preview.png"
    with Image.open(preview) as image:
        assert image.width >= 1200 and image.height >= 700

    brief = PdfReader(ROOT / "docs" / "EXECUTIVE_BRIEF.pdf")
    assert len(brief.pages) == 1
    assert brief.metadata.author == "Kazmir Fahrier"
    brief_text = " ".join(brief.pages[0].extract_text().split()).lower()
    kpis = {row["metric"]: row for row in csv_rows(powerbi_dir / "executive_kpis.csv")}
    for metric in ["Participant weighted daily steps", "Participant weighted 10k step day share"]:
        assert kpis[metric]["display_value"] in brief_text, metric
    assert all(row["title"].lower() in brief_text for row in experiments)
    for section in ["business question", "what the evidence says", "decision limits", "quality gate: pass"]:
        assert section in brief_text, section

    assert not list(ROOT.rglob("*.pbix"))
    print("SQL, Power BI, dashboard, and executive brief checks passed.")


if __name__ == "__main__":
    main()
