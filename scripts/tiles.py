"""Build PMTiles from the dbt post-hook exports and publish them to GCS.

The geometry models (fact_sites, fact_streets) carry an
`export_tile_source` post-hook that writes their latest year to
<export_dir>/<layer>.fgb whenever they build with `tiles_export_dir` set.
This script turns each export into a PMTiles file with tippecanoe and
uploads it next to the catalog:

    gs://stmsn-meta/tiles/<layer>/<layer>-<year>-<UTC stamp>.pmtiles   (immutable)
    gs://stmsn-meta/tiles/manifest.json                                (no-cache)

Geometry-free "web assets" ride along: models with an export_web_asset
post-hook (macros/export_web_asset.sql; every overlay has one) write their
latest year to <export_dir>/<model>.parquet, and each one is uploaded as

    gs://stmsn-meta/tiles/assets/<model>/<model>-<year>-<UTC stamp>.parquet  (immutable)

and listed under "assets" in the manifest, keyed by model name. Apps read the
columns they need from these with range requests for a fast first paint, and
only attach the DuckLake catalog for drill-down queries.

Tile and asset files are never overwritten: a browser holding an older
manifest keeps reading a consistent file, so they can be cached for a year.
The manifest is the only mutable object and points at the current file for
each layer and asset. Older versions beyond KEEP_VERSIONS are deleted.

Run directly to rebuild from an existing export directory:

    uv run python scripts/tiles.py <export_dir> [--dry-run]
"""

import argparse
import json
import shutil
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path

BUCKET = "stmsn-meta"
PREFIX = "tiles"
PUBLIC_BASE = f"https://storage.googleapis.com/{BUCKET}/{PREFIX}"
KEEP_VERSIONS = 2  # current + previous, so tabs opened before a rebuild keep working

# Zoom ranges, in MapLibre's 512px-tile zooms at Madison's latitude: z12 ~14 m/px
# (whole city on screen), z14 ~3.5 m/px (neighborhood), z16 ~0.9 m/px (lot lines
# crisp; maps overzoom past it). No parcels layer: every parcel has its site's
# exact shape, so it would only stack duplicate polygons (condo units); apps attach
# parcel data to sites by site_parcel_id.
#
# sites starts at z9, the zoom MapLibre fetches at the app's widest view (9.5), so
# an app can show every parcel citywide when the user asks for them. Apps that
# blend to districts / area plans when zoomed out should give their site layers a
# minzoom of their own so these low-zoom tiles are only fetched when shown. At
# z9-z11 lots are a pixel or two wide, so `extra` keeps every site rather than
# letting tippecanoe thin them: tiny-polygon reduction would drop most small lots
# and the default 500 KB tile cap would drop more (the densest z9 tile is ~510 KB).
LAYERS = {
    "sites": {
        "minzoom": 9, "maxzoom": 16, "year_col": "parcel_year",
        "extra": ["--no-tiny-polygon-reduction", "--maximum-tile-bytes", "1000000"],
    },
    "streets": {"minzoom": 11, "maxzoom": 16, "year_col": "street_year"},
}


def build_pmtiles(source: Path, layer: str, out_dir: Path) -> Path:
    cfg = LAYERS[layer]
    out = out_dir / f"{layer}.pmtiles"
    subprocess.run(
        [
            "tippecanoe",
            "--output", str(out),
            "--layer", layer,
            "--minimum-zoom", str(cfg["minzoom"]),
            "--maximum-zoom", str(cfg["maxzoom"]),
            # FlatGeobuf int64 columns arrive as strings; the app filters on year
            "--attribute-type", f"{cfg['year_col']}:int",
            # Drop (never merge) features where tiles get too dense: merging
            # would lose the per-feature IDs the app joins metrics on.
            "--drop-densest-as-needed",
            "--extend-zooms-if-still-dropping",
            *cfg.get("extra", []),
            "--force",
            "--quiet",
            str(source),
        ],
        check=True,
    )
    return out


def source_year(source: Path, year_col: str) -> int:
    import duckdb

    con = duckdb.connect()
    con.execute("install spatial; load spatial")
    return con.execute(f"select max({year_col}) from st_read(?)", [str(source)]).fetchone()[0]


def parquet_year(source: Path) -> int:
    """Latest year in a web asset; export_web_asset records which column holds it."""
    import duckdb

    con = duckdb.connect()
    row = con.execute(
        "select value::varchar from parquet_kv_metadata(?) where key::varchar = 'year_column'",
        [str(source)],
    ).fetchone()
    if row is None:
        raise ValueError(f"tiles: {source.name} has no year_column metadata (not an export_web_asset file?)")
    col = row[0].replace('"', '""')
    return con.execute(f'select max("{col}") from read_parquet(?)', [str(source)]).fetchone()[0]


def update_manifest(bucket, entries: dict, assets: dict | None = None) -> dict:
    """Read-modify-write the manifest, failing rather than clobbering a concurrent write."""
    blob = bucket.blob(f"{PREFIX}/manifest.json")
    if blob.exists():
        blob.reload()
        manifest = json.loads(blob.download_as_text(if_generation_match=blob.generation))
        generation = blob.generation
    else:
        manifest, generation = {}, 0  # 0 = only create if still absent
    manifest.setdefault("layers", {}).update(entries)
    if assets:
        manifest.setdefault("assets", {}).update(assets)
    manifest["updated_at"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
    blob.cache_control = "no-cache"
    blob.upload_from_string(
        json.dumps(manifest, indent=2),
        content_type="application/json",
        if_generation_match=generation,
    )
    return manifest


def prune(bucket, layer: str, keep_name: str) -> list[str]:
    """Delete all but the newest KEEP_VERSIONS files under tiles/<layer>/ (a
    tile layer, or "assets/<name>" for a web asset).

    Deletes by generation: stmsn-meta is versioned, and a plain delete would
    leave each old file behind as a noncurrent version.
    """
    blobs = sorted(
        bucket.list_blobs(prefix=f"{PREFIX}/{layer}/"),
        key=lambda b: b.time_created,
        reverse=True,
    )
    deleted = []
    for blob in blobs[KEEP_VERSIONS:]:
        if blob.name == keep_name:
            continue
        bucket.blob(blob.name, generation=blob.generation).delete()
        deleted.append(blob.name)
    return deleted


def publish(export_dir: Path, dry_run: bool = False) -> dict:
    """Build and upload a PMTiles file for every layer export in export_dir,
    and upload every web asset export next to them."""
    export_dir = Path(export_dir)
    sources = {p.stem: p for p in sorted(export_dir.glob("*.fgb")) if p.stem in LAYERS}
    asset_sources = {p.stem: p for p in sorted(export_dir.glob("*.parquet"))}
    if not sources and not asset_sources:
        print("tiles: no layer or asset exports found, nothing to publish")
        return {}
    if sources and shutil.which("tippecanoe") is None:
        raise RuntimeError(
            "tiles: tippecanoe is not on PATH. It ships in the runner image; locally, "
            "install it or pass --no-tiles to scripts/entrypoint.py (`just prod ... --no-tiles`)."
        )

    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    bucket = None
    if not dry_run:
        from google.cloud import storage

        bucket = storage.Client().bucket(BUCKET)

    entries = {}
    with tempfile.TemporaryDirectory(prefix="stmsn-tiles-") as tmp:
        for layer, source in sources.items():
            year = source_year(source, LAYERS[layer]["year_col"])
            pmtiles = build_pmtiles(source, layer, Path(tmp))
            name = f"{PREFIX}/{layer}/{layer}-{year}-{stamp}.pmtiles"
            size_mb = pmtiles.stat().st_size / 1e6
            entries[layer] = {
                "url": f"https://storage.googleapis.com/{BUCKET}/{name}",
                "year": year,
                "minzoom": LAYERS[layer]["minzoom"],
                "maxzoom": LAYERS[layer]["maxzoom"],
                "built_at": stamp,
            }
            if dry_run:
                kept = export_dir / pmtiles.name
                shutil.copy(pmtiles, kept)
                print(f"tiles: [dry run] {layer} {year}: {size_mb:.1f} MB -> {kept} (would upload {name})")
                continue
            blob = bucket.blob(name)
            blob.cache_control = "public, max-age=31536000, immutable"
            blob.upload_from_filename(
                str(pmtiles), content_type="application/vnd.pmtiles", if_generation_match=0
            )
            print(f"tiles: uploaded {layer} {year}: {size_mb:.1f} MB -> gs://{BUCKET}/{name}")

    assets = {}
    for asset, source in asset_sources.items():
        year = parquet_year(source)
        name = f"{PREFIX}/assets/{asset}/{asset}-{year}-{stamp}.parquet"
        size = source.stat().st_size
        assets[asset] = {
            "url": f"https://storage.googleapis.com/{BUCKET}/{name}",
            "year": year,
            "bytes": size,
            "built_at": stamp,
        }
        if dry_run:
            print(f"tiles: [dry run] asset {asset} {year}: {size / 1e6:.2f} MB (would upload {name})")
            continue
        blob = bucket.blob(name)
        blob.cache_control = "public, max-age=31536000, immutable"
        blob.upload_from_filename(
            str(source), content_type="application/vnd.apache.parquet", if_generation_match=0
        )
        print(f"tiles: uploaded asset {asset} {year}: {size / 1e6:.2f} MB -> gs://{BUCKET}/{name}")

    if dry_run:
        return {"layers": entries, "assets": assets}

    update_manifest(bucket, entries, assets)
    print(f"tiles: manifest updated at {PUBLIC_BASE}/manifest.json")
    for layer, entry in entries.items():
        current = entry["url"].split(f"{BUCKET}/", 1)[1]
        for name in prune(bucket, layer, current):
            print(f"tiles: deleted old {name}")
    for asset, entry in assets.items():
        current = entry["url"].split(f"{BUCKET}/", 1)[1]
        for name in prune(bucket, f"assets/{asset}", current):
            print(f"tiles: deleted old {name}")
    return {"layers": entries, "assets": assets}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("export_dir", type=Path, help="directory holding <layer>.fgb exports")
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="build the .pmtiles next to the exports; upload nothing",
    )
    args = parser.parse_args()
    publish(args.export_dir, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
