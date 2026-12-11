import argparse
import subprocess

from stmsn_catalog import synced_catalog

TARGET = "prod"   # fixed fact about this runner — not parameterized
PROFILES_DIR = "profiles"


def run_ingest(select: str, dry_run: bool = False) -> None:
    """Ingest every source the selector touches, reading config from this
    project's dbt sources (loader: picks the pipeline, tags: the selector).

    Deliberately *outside* the synced_catalog() block below: stmsn-ingest keeps
    its own pull/push cycle over the same catalog, and nesting two optimistic
    generation-matched cycles makes the outer push fail. Ingestion syncs, closes,
    and only then does dbt open its own.
    """
    from stmsn_ingest.cli import main as ingest_main

    argv = ["run", "--select", select, "--dbt-project", "."]
    if dry_run:
        argv.append("--dry-run")
    ingest_main(argv)


def run_build(select: str, full_refresh: bool = False) -> None:
    cmd = ["dbt", "build", "--target", TARGET, "--profiles-dir", PROFILES_DIR]
    if select:
        cmd += ["--select", select]
    if full_refresh:
        cmd.append("--full-refresh")
    subprocess.run(cmd, check=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="Run dbt build with catalog sync.")
    parser.add_argument(
        "select",
        nargs="*",
        help="dbt node selector(s), e.g. tag:daily or source:routes+",
    )
    parser.add_argument("--push-on-failure", action="store_true")
    parser.add_argument("--full-refresh", action="store_true")
    parser.add_argument(
        "--with-ingest",
        action="store_true",
        help="Ingest each selector's sources first; requires tag: selectors",
    )
    parser.add_argument(
        "--ingest-dry-run",
        action="store_true",
        help="With --with-ingest: sample to a temp dir, touching neither GCS nor the catalog",
    )
    args = parser.parse_args()

    if args.with_ingest:
        if not args.select:
            parser.error("--with-ingest requires a selector, e.g. tag:monthly")
        for sel in args.select:
            run_ingest(sel, dry_run=args.ingest_dry_run)

    with synced_catalog(push_on_failure=args.push_on_failure):
        if not args.select:
            run_build("", full_refresh=args.full_refresh)
        else:
            for sel in args.select:
                run_build(sel, full_refresh=args.full_refresh)


if __name__ == "__main__":
    main()
