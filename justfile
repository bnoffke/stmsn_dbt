# stmsn — build & publish
# run `just` (or `just --list`) to see recipes

# loads GCS_KEY_ID / GCS_SECRET from .env (gitignored) for profiles/profiles.yml
set dotenv-load

default:
    @just --list

# pull catalog from stmsn-meta, dbt build --target prod (optionally --select), push catalog back
prod *args="":
    uv run python scripts/entrypoint.py {{args}}

# rebuild the geometry models and republish their PMTiles to gs://stmsn-meta/tiles/
# (needs tippecanoe on PATH; the runner image has it)
tiles:
    uv run python scripts/entrypoint.py "fact_parcels fact_sites fact_streets"

# build .pmtiles from post-hook exports in <dir> without uploading
tiles-dry-run dir:
    uv run python scripts/tiles.py {{dir}} --dry-run

# one-off SQL against the prod catalog (pull → execute → push); for maintenance dbt
# can't express, e.g. `just sql "drop table stmsn.gold.orphan" --cleanup`
sql query *flags="":
    uv run python scripts/run_sql.py "{{query}}" {{flags}}

# build and push stmsn-runner image to Artifact Registry (SHA tag + latest)
publish-image:
    #!/usr/bin/env bash
    set -euo pipefail
    PROJECT=$(gcloud config get-value project)
    IMAGE="us-central1-docker.pkg.dev/${PROJECT}/stmsn/stmsn-runner"
    SHA=$(git rev-parse --short HEAD)
    gcloud builds submit --tag "${IMAGE}:${SHA}"
    gcloud artifacts docker tags add "${IMAGE}:${SHA}" "${IMAGE}:latest"

# create local dev ducklake catalog (.ducklake/dev.ducklake, data in .ducklake/dev_data/)
bootstrap-dev:
    mkdir -p .ducklake
    uv run duckdb -f scripts/bootstrap_dev.sql

# dbt against the local dev catalog (bronze still reads from GCS via .env creds)
dev *args="":
    uv run dbt build --target dev --profiles-dir profiles {{args}}

# ingest a tag's sources from the dbt sources, then dbt build the same tag
ingest-build tag *args="":
    uv run python scripts/entrypoint.py {{tag}} --with-ingest {{args}}

# ingestion only, no dbt build (config read from models/**/*.yml sources)
ingest *args="":
    uv run stmsn-ingest run --dbt-project . --dbt-profiles-dir profiles {{args}}

# check the sources' ingest metadata and paths — no GCS, no catalog
validate-ingest:
    uv run stmsn-ingest validate-dbt --dbt-project . --dbt-profiles-dir profiles
