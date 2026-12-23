"""Break copies of the source files on purpose and confirm that the quality gate notices."""

from __future__ import annotations

import os
import shutil
import tempfile
from pathlib import Path
from typing import Callable

import duckdb


ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
SQL_FILES = sorted((ROOT / "sql").glob("*.sql"))


def failed_checks(raw_dir: Path) -> set[str]:
    """Build the warehouse in memory from one set of source files and list failed checks."""
    previous = Path.cwd()
    os.chdir(raw_dir.parents[1])
    try:
        with duckdb.connect() as connection:
            for sql_path in SQL_FILES:
                connection.execute(sql_path.read_text(encoding="utf-8"))
            return {
                name
                for (name,) in connection.execute(
                    "SELECT check_name FROM vw_quality_checks WHERE NOT passed"
                ).fetchall()
            }
    finally:
        os.chdir(previous)


def edit_lines(filename: str, edit: Callable[[list[str]], list[str]]) -> Callable[[Path], None]:
    """Return a function that rewrites one source file inside a copied folder."""

    def apply(raw_dir: Path) -> None:
        path = raw_dir / filename
        lines = path.read_text(encoding="utf-8-sig").splitlines()
        path.write_text("\n".join(edit(lines)) + "\n", encoding="utf-8")

    return apply


def without_first_field(line: str) -> str:
    return "," + line.split(",", 1)[1]


def with_steps(line: str, column: int, steps: int) -> str:
    fields = line.split(",")
    fields[column] = str(steps)
    return ",".join(fields)


def main() -> None:
    # Each case names the checks that must fail when the source is broken in that way.
    cases: dict[str, tuple[Callable[[Path], None], set[str]]] = {
        "a repeated activity day": (
            edit_lines("dailyActivity_merged.csv", lambda lines: lines + [lines[1]]),
            {"daily_duplicate_keys", "daily_source_rows"},
        ),
        "an hourly row without a participant": (
            edit_lines(
                "hourlySteps_merged.csv",
                lambda lines: [lines[0], without_first_field(lines[1])] + lines[2:],
            ),
            {"hourly_null_keys", "hourly_join_rows", "full_days_without_24_hours"},
        ),
        "a daily total that the hourly file does not support": (
            edit_lines(
                "dailyActivity_merged.csv",
                lambda lines: [lines[0], with_steps(lines[1], 2, 99999)] + lines[2:],
            ),
            {"daily_hourly_step_gaps"},
        ),
    }

    with tempfile.TemporaryDirectory() as folder:
        for number, (description, (break_source, expected)) in enumerate(cases.items()):
            raw_dir = Path(folder) / str(number) / "data" / "raw"
            shutil.copytree(RAW, raw_dir)
            assert not failed_checks(raw_dir), "The unchanged source must pass every check."
            break_source(raw_dir)
            failed = failed_checks(raw_dir)
            assert expected <= failed, f"{description}: expected {expected}, got {failed}"

        # A date in another format must stop the build instead of being guessed.
        raw_dir = Path(folder) / "dates" / "data" / "raw"
        shutil.copytree(RAW, raw_dir)
        edit_lines(
            "dailyActivity_merged.csv",
            lambda lines: [lines[0], lines[1].replace("4/12/2016", "2016.04.12")] + lines[2:],
        )(raw_dir)
        try:
            failed_checks(raw_dir)
        except duckdb.Error:
            pass
        else:
            raise AssertionError("A date in another format was accepted.")

    print("The quality gate fails when the source files are broken.")


if __name__ == "__main__":
    main()
