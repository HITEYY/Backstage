"""Refresh standalone BackUI sources in sibling apps. Run with --check to detect drift."""
import argparse
from pathlib import Path

root = Path(__file__).resolve().parents[1]
kit = root / "BackKit"
apps = "Clipback Snapback Bayback Popback Tuckback Notchback Widgetback Packback Folderback".split()
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
changed = []
for app in apps:
    dest = root.parent / app / ("vendor" if app == "Packback" else "Vendor") / "BackKit"
    if not (root.parent / app).is_dir():
        parser.error(f"Missing project {app}")
    files = {p.relative_to(kit): p.read_bytes() for m in ("BackMenu", "BackUI")
             for p in (kit / "Sources" / m).rglob("*") if p.suffix in (".swift", ".m", ".h", ".modulemap")}
    if app == "Folderback":
        files = {p: data for p, data in files.items() if p.suffix == ".h"}
    else:
        manifest = (kit / "Package.swift").read_text().replace('["BackCore", "BackUI", "BackIPC", "BackUpdater"]', '["BackUI"]')
        files[Path("Package.swift")] = manifest.encode()
    for rel, data in files.items():
        path = dest / rel
        if path.is_file() and path.read_bytes() == data:
            continue
        changed.append(path)
        if not args.check:
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(data)
    for path in (dest / "Sources").rglob("*"):
        if path.is_file() and path.relative_to(dest) not in files:
            parser.error(f"Review unexpected source {path}")
if changed and args.check:
    parser.error(f"{len(changed)} stale files, first is {changed[0]}")
print(f"BackUI checked in {len(apps)} apps, {len(changed)} files refreshed")
