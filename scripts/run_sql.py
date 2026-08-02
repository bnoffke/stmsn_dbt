import argparse
import json
import subprocess

from stmsn_catalog import synced_catalog

TARGET = "prod"   # fixed fact about this runner — not parameterized
PROFILES_DIR = "profiles"


def split_statements(sql: str) -> list[str]:
    """Split on semicolons that actually terminate a statement.

    The duckdb adapter's execute() takes one statement at a time, but pasted SQL
    is usually semicolon-joined. Semicolons inside string literals, quoted
    identifiers, dollar quotes and comments are not separators, so scan rather
    than str.split. Backslash escapes are not honoured — duckdb only treats them
    as escapes in E'' strings, which this does not attempt to support.
    """
    statements: list[str] = []
    start = 0
    i = 0
    n = len(sql)
    while i < n:
        ch = sql[i]
        if ch in "'\"":
            i += 1
            while i < n:
                if sql[i] == ch:
                    if i + 1 < n and sql[i + 1] == ch:  # doubled = literal quote
                        i += 2
                        continue
                    break
                i += 1
        elif sql.startswith("--", i):
            i = sql.find("\n", i)
            if i == -1:
                break
        elif sql.startswith("/*", i):
            end = sql.find("*/", i + 2)
            i = n if end == -1 else end + 1
        elif sql.startswith("$$", i):
            end = sql.find("$$", i + 2)
            i = n if end == -1 else end + 1
        elif ch == ";":
            statements.append(sql[start:i])
            start = i + 1
        i += 1
    statements.append(sql[start:])
    return [s for s in (s.strip() for s in statements) if s]


def run_operation(name: str, macro_args: dict | None = None) -> None:
    cmd = ["dbt", "run-operation", name, "--target", TARGET, "--profiles-dir", PROFILES_DIR]
    if macro_args:
        cmd += ["--args", json.dumps(macro_args)]
    subprocess.run(cmd, check=True)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Run one-off SQL against the prod catalog, with catalog sync.",
    )
    parser.add_argument(
        "sql",
        nargs="+",
        help="SQL — semicolon-separated and/or one statement per argument, run in order",
    )
    parser.add_argument("--push-on-failure", action="store_true")
    parser.add_argument(
        "--cleanup",
        action="store_true",
        help="expire snapshots and delete unreferenced data files afterwards "
             "(run-operation doesn't fire the on-run-end hook)",
    )
    args = parser.parse_args()

    statements = [stmt for arg in args.sql for stmt in split_statements(arg)]
    if not statements:
        parser.error("no SQL statements to run")

    with synced_catalog(push_on_failure=args.push_on_failure):
        for stmt in statements:
            run_operation("run_sql", {"sql": stmt})
        if args.cleanup:
            run_operation("ducklake_cleanup")


if __name__ == "__main__":
    main()
