import argparse
import json
import subprocess
import tempfile
from pathlib import Path

from stmsn_catalog import synced_catalog

import tiles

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


def run_build(select: str, full_refresh: bool = False, tiles_dir: Path | None = None) -> None:
    cmd = ["dbt", "build", "--target", TARGET, "--profiles-dir", PROFILES_DIR]
    if tiles_dir:
        # Geometry models' export_tile_source post-hooks write here when they build
        cmd += ["--vars", json.dumps({"tiles_export_dir": str(tiles_dir)})]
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
    parser.add_argument(
        "--no-tiles",
        action="store_true",
        help="Skip exporting and publishing PMTiles for geometry models that build",
    )
    args = parser.parse_args()

    if args.with_ingest:
        if not args.select:
            parser.error("--with-ingest requires a selector, e.g. tag:monthly")
        for sel in args.select:
            run_ingest(sel, dry_run=args.ingest_dry_run)

    with tempfile.TemporaryDirectory(prefix="stmsn-tile-exports-") as tmp:
        tiles_dir = None if args.no_tiles else Path(tmp)
        with synced_catalog(push_on_failure=args.push_on_failure):
            for sel in args.select or [""]:
                run_build(sel, full_refresh=args.full_refresh, tiles_dir=tiles_dir)

        # Only after the catalog push succeeds, so published tiles always match
        # published data. Only layers whose model built this run are exported,
        # so the nightly tag:daily run publishes nothing.
        if tiles_dir:
            tiles.publish(tiles_dir)


if __name__ == "__main__":
    main()
