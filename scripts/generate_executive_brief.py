"""Generate the one page Bellabeat executive brief."""

from __future__ import annotations

import csv
from pathlib import Path

from reportlab.lib.colors import HexColor
from reportlab.lib.pagesizes import letter
from reportlab.pdfbase.pdfmetrics import stringWidth
from reportlab.pdfgen import canvas


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "docs" / "EXECUTIVE_BRIEF.pdf"
PROCESSED = ROOT / "data" / "processed"

INK = HexColor("#0F172A")
MUTED = HexColor("#64748B")
TEAL = HexColor("#0F766E")
TEAL_DARK = HexColor("#0B2F36")
CORAL = HexColor("#F97360")
GOLD = HexColor("#EAB308")
PALE = HexColor("#F1F5F9")
LINE = HexColor("#E2E8F0")
WHITE = HexColor("#FFFFFF")


def read_table(filename: str, key: str | None = None):
    """Read a pipeline output as a list of rows, or as a dictionary keyed by one column."""
    with (PROCESSED / filename).open(encoding="utf-8", newline="") as handle:
        table = list(csv.DictReader(handle))
    return {row[key]: row for row in table} if key else table


def brief_facts() -> dict[str, str]:
    """Collect every number in the brief from the pipeline outputs."""
    metrics = read_table("summary_participant_metrics.csv", key="metric")
    steps = metrics["Average daily steps"]
    sedentary = metrics["Sedentary hours on days with a sleep record"]
    goal = metrics["Share of days reaching 10k steps"]
    weekday = read_table("summary_weekday_participant.csv")
    hourly = read_table("summary_hourly_participant.csv")
    top_day = max(weekday, key=lambda row: float(row["avg_steps"]))
    top_hour = max(hourly, key=lambda row: float(row["avg_steps"]))
    difference = read_table("summary_weekday_differences.csv")[0]
    coverage = read_table("sql_coverage.csv", key="dataset")
    groups = read_table("summary_sleep_coverage_groups.csv", key="sleep_coverage_group")
    within = [
        row
        for row in read_table("summary_sleep_association.csv")
        if row["estimand"] == "Within participant association"
    ]
    if not all(float(row["ci_low"]) < 0 < float(row["ci_high"]) for row in within):
        raise RuntimeError("The sleep result changed. Rewrite the brief before publishing it.")
    checks = read_table("sql_quality_checks.csv")
    all_passed = all(row["passed"].lower() == "true" for row in checks)
    source_days = sum(int(row["days"]) for row in read_table("sql_day_status.csv"))
    full_days = sum(
        int(row["days"])
        for row in read_table("sql_day_status.csv")
        if row["used_in_analysis"].lower() == "true"
    )

    def interval(row: dict[str, str], spec: str) -> str:
        return f'{float(row["ci_low"]):{spec}} to {float(row["ci_high"]):{spec}}'

    return {
        "participants": steps["participants"],
        "steps": f'{float(steps["estimate"]):,.0f}',
        "steps_interval": interval(steps, ",.0f"),
        "goal_share": f'{100 * float(goal["estimate"]):.1f}%',
        "top_day": top_day["day_of_week"],
        "top_day_steps": f'{float(top_day["avg_steps"]):,.0f}',
        "top_hour": f'{int(top_hour["hour_of_day"]):02d}:00',
        "low_day": difference["compared_with"],
        "day_gap": f'{float(difference["avg_difference_steps"]):,.0f}',
        "day_gap_interval": interval(difference, ",.0f"),
        "sedentary": f'{float(sedentary["estimate"]):.1f}',
        "sedentary_interval": interval(sedentary, ".1f"),
        "sedentary_people": sedentary["participants"],
        "sleep_people": coverage["Daily sleep"]["participants"],
        "weight_people": coverage["Weight log"]["participants"],
        "sleep_most": groups["At least half of their days"]["participants"],
        "sleep_some": groups["Fewer than half of their days"]["participants"],
        "sleep_none": groups["No days with a sleep record"]["participants"],
        "full_days": f"{full_days:,}",
        "source_days": f"{source_days:,}",
        "gate": "QUALITY GATE: PASS" if all_passed else "QUALITY GATE: REVIEW",
    }


def wrapped_lines(text: str, font: str, size: float, width: float) -> list[str]:
    words = text.split()
    lines: list[str] = []
    current = ""
    for word in words:
        candidate = word if not current else f"{current} {word}"
        if stringWidth(candidate, font, size) <= width:
            current = candidate
        else:
            if current:
                lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines


def draw_text(
    pdf: canvas.Canvas,
    text: str,
    x: float,
    y: float,
    width: float,
    font: str = "Helvetica",
    size: float = 8.5,
    color=MUTED,
    leading: float = 11,
) -> float:
    pdf.setFillColor(color)
    pdf.setFont(font, size)
    for line in wrapped_lines(text, font, size, width):
        pdf.drawString(x, y, line)
        y -= leading
    return y


def section_label(pdf: canvas.Canvas, text: str, x: float, y: float) -> None:
    pdf.setFillColor(TEAL)
    pdf.setFont("Helvetica-Bold", 8)
    pdf.drawString(x, y, text.upper())


def numbered_item(
    pdf: canvas.Canvas,
    number: int,
    title: str,
    body: str,
    x: float,
    y: float,
    width: float,
    accent=TEAL,
) -> float:
    pdf.setFillColor(accent)
    pdf.circle(x + 8, y - 2, 8, fill=1, stroke=0)
    pdf.setFillColor(WHITE)
    pdf.setFont("Helvetica-Bold", 7)
    pdf.drawCentredString(x + 8, y - 4.3, str(number))
    pdf.setFillColor(INK)
    pdf.setFont("Helvetica-Bold", 9)
    pdf.drawString(x + 23, y, title)
    return draw_text(pdf, body, x + 23, y - 13, width - 23, size=7.7, leading=9.5)


def main() -> None:
    facts = brief_facts()
    experiments = read_table("product_experiments.csv")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    pdf = canvas.Canvas(
        str(OUTPUT), pagesize=letter, pageCompression=1, invariant=1
    )
    width, height = letter
    pdf.setTitle("Bellabeat Usage Intelligence Executive Brief")
    pdf.setAuthor("Kazmir Fahrier")
    pdf.setSubject("Wearable usage analytics and product experiment recommendations")

    pdf.setFillColor(TEAL_DARK)
    pdf.rect(0, height - 126, width, 126, fill=1, stroke=0)
    pdf.setFillColor(WHITE)
    pdf.setFont("Helvetica-Bold", 22)
    pdf.drawString(38, height - 51, "Bellabeat Usage Intelligence")
    pdf.setFont("Helvetica", 10)
    pdf.setFillColor(HexColor("#CCFBF1"))
    pdf.drawString(38, height - 70, "Executive brief | Evidence led product analytics")
    draw_text(
        pdf,
        "Business question: What can this wearable usage sample support about activity patterns, opportunities for the Bellabeat app, and the evidence needed before rollout?",
        38,
        height - 92,
        455,
        font="Helvetica",
        size=8.3,
        color=WHITE,
        leading=10.5,
    )
    pdf.setFillColor(CORAL)
    pdf.roundRect(505, height - 98, 69, 30, 7, fill=1, stroke=0)
    pdf.setFillColor(WHITE)
    pdf.setFont("Helvetica-Bold", 8)
    pdf.drawCentredString(539.5, height - 80, "APR TO MAY")
    pdf.setFont("Helvetica", 6.5)
    pdf.drawCentredString(539.5, height - 90, "2016 SAMPLE")

    cards = [
        (facts["participants"], "activity participants", TEAL),
        (facts["steps"], f'participant weighted steps ({facts["steps_interval"]})', CORAL),
        (facts["goal_share"], "days reaching 10k steps", GOLD),
    ]
    card_y = height - 213
    card_w = 166
    for index, (value, label, accent) in enumerate(cards):
        x = 38 + index * 179
        pdf.setFillColor(WHITE)
        pdf.setStrokeColor(LINE)
        pdf.roundRect(x, card_y, card_w, 66, 8, fill=1, stroke=1)
        pdf.setFillColor(accent)
        pdf.rect(x, card_y + 62, card_w, 4, fill=1, stroke=0)
        pdf.setFillColor(INK)
        pdf.setFont("Helvetica-Bold", 19)
        pdf.drawString(x + 14, card_y + 33, value)
        pdf.setFillColor(MUTED)
        pdf.setFont("Helvetica", 7.5)
        pdf.drawString(x + 14, card_y + 17, label)

    left_x, right_x = 38, 321
    section_label(pdf, "What the evidence says", left_x, height - 242)
    y = height - 261
    y = numbered_item(
        pdf,
        1,
        f'{facts["top_day"]} activity is highest',
        f'Average steps peak at {facts["top_day_steps"]} on {facts["top_day"]}, '
        f'{facts["day_gap"]} more than the same people walk on {facts["low_day"]} '
        f'(95% interval {facts["day_gap_interval"]}). Hourly activity peaks near {facts["top_hour"]}.',
        left_x,
        y,
        250,
    ) - 10
    y = numbered_item(
        pdf,
        2,
        "Sedentary time remains substantial",
        f'On days with a sleep record, {facts["sedentary_people"]} people average {facts["sedentary"]} '
        f'sedentary hours (95% interval {facts["sedentary_interval"]}). Other days cannot separate '
        "sitting from sleeping.",
        left_x,
        y,
        250,
        CORAL,
    ) - 10
    numbered_item(
        pdf,
        3,
        "Sleep evidence is inconclusive",
        "Within the same person, more steps are not reliably linked to longer or shorter sleep, "
        "on the night after or the night before. Both intervals include zero.",
        left_x,
        y,
        250,
        GOLD,
    )

    section_label(pdf, "What to test in the Bellabeat app", right_x, height - 242)
    y = height - 261
    for number, (experiment, accent) in enumerate(zip(experiments, (TEAL, CORAL, GOLD)), start=1):
        hypothesis, metric, guardrail = (
            experiment[column][0].lower() + experiment[column][1:]
            for column in ("hypothesis", "primary_metric", "guardrail")
        )
        y = numbered_item(
            pdf,
            number,
            experiment["title"],
            f"Hypothesis: {hypothesis}. Measure: {metric}. Guardrail: {guardrail}.",
            right_x,
            y,
            253,
            accent,
        ) - 10

    limit_y = 126
    pdf.setFillColor(PALE)
    pdf.roundRect(38, limit_y, 536, 105, 10, fill=1, stroke=0)
    section_label(pdf, "Decision limits", 54, limit_y + 83)
    limitations = [
        (
            "Coverage",
            f'{facts["participants"]} activity, {facts["sleep_people"]} sleep, and '
            f'{facts["weight_people"]} weight participants. Sleep gaps are not random: '
            f'{facts["sleep_most"]} people have sleep on at least half of their days, '
            f'{facts["sleep_some"]} on fewer, and {facts["sleep_none"]} on none.',
        ),
        ("Generalization", "A small 2016 convenience sample cannot represent Bellabeat customers or current behavior."),
        ("Causality", "Observational associations support hypotheses, not product impact claims. Use randomized tests."),
    ]
    for index, (title, body) in enumerate(limitations):
        x = 54 + index * 173
        pdf.setFillColor(INK)
        pdf.setFont("Helvetica-Bold", 8.5)
        pdf.drawString(x, limit_y + 61, title)
        draw_text(pdf, body, x, limit_y + 47, 151, size=7.3, leading=9)

    pdf.setStrokeColor(LINE)
    pdf.line(38, 96, 574, 96)
    pdf.setFillColor(INK)
    pdf.setFont("Helvetica-Bold", 7.5)
    pdf.drawString(38, 78, "Method")
    draw_text(
        pdf,
        f'{facts["full_days"]} of {facts["source_days"]} source days are used: days without wear and each '
        "person's last, cut short day are left out. Equal participant weighting and participant "
        "bootstrap intervals throughout.",
        83,
        78,
        385,
        size=7.2,
        leading=8.5,
    )
    pdf.setFillColor(TEAL)
    pdf.setFont("Helvetica-Bold", 7)
    pdf.drawRightString(574, 78, facts["gate"])
    pdf.setFillColor(MUTED)
    pdf.setFont("Helvetica", 6.5)
    pdf.drawString(38, 44, "Source: Fitabase Data 4.12.16 to 5.12.16. Reproducible project outputs provide full definitions and intervals.")
    pdf.drawRightString(574, 44, "Kazmir Fahrier")

    pdf.showPage()
    pdf.save()
    print(f"Executive brief written to {OUTPUT}")


if __name__ == "__main__":
    main()
