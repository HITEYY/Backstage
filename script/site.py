"""Build the Pages catalog from the app. Optional --zip PATH packages only public assets."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / 'Sources/Backstage/Models'
SITE = ROOT / 'website'
LANGS = 'ko en ja zh-Hans zh-Hant de fr es ru'.split()


def _parse_rows():
    rows = {}
    for line in (MODELS / 'PortalStringsTable.swift').read_text().splitlines():
        if not line.startswith('//') and '|' in line:
            cells = line.split('|')
            if len(cells) != len(LANGS):
                raise ValueError(f'Invalid language count in {cells[0]}')
            if cells[0] in rows:
                raise ValueError(f'Duplicate translation: {cells[0]}')
            rows[cells[0]] = dict(zip(LANGS, cells))
    return rows


def catalog_items():
    source = (MODELS / 'Product.swift').read_text()
    pattern = re.compile(
        r'Product\(\s*id:\s*"([A-Za-z0-9_-]+)"\s*,\s*bundleID:\s*(?:"([^"]+)"|nil)\s*,\s*category:\s*"([^"]+)"\s*,\s*summary:\s*"([^"]+)"\s*\)'
    )
    entries = pattern.findall(source)
    if not entries or len(entries) != len(re.findall(r'Product\(\s*id:', source)):
        raise ValueError('Check Product.catalog for malformed entries or missing localized summaries.')
    ids = [e[0] for e in entries]
    if len(set(ids)) != len(ids):
        raise ValueError('Check Product.catalog for duplicate IDs or missing localized summaries.')
    rows = _parse_rows()
    items = []
    for name, bundle_id, category, summary in entries:
        if not all(rows.get(category, {}).get(lang, '').strip() for lang in LANGS):
            raise ValueError(f'Missing category translation: {category}')
        items.append({
            'id': name,
            'bundleID': bundle_id or None,
            'category': category,
            'summary': summary,
            'categories': rows.get(category, {'ko': category}),
            'summaries': rows.get(summary, {'ko': summary}),
        })
    return items


def products():
    return {item['id']: item['summaries'] for item in catalog_items()}


def icon(name):
    target = SITE / 'icons' / (name + '.webp')
    if not target.exists():
        sources = list(Path('/Applications/Backstage', name + '.app', 'Contents/Resources').glob('*.icns'))
        if len(sources) == 1:
            with tempfile.TemporaryDirectory() as folder:
                png = Path(folder) / 'icon.png'
                subprocess.run(['sips', '-s', 'format', 'png', '-Z', '256', sources[0], '--out', png], check=True)
                subprocess.run(['cwebp', '-quiet', '-q', '92', png, '-o', target], check=True)
        else:
            print('Missing icon, using Backstage:', name)
            return None
    return target.relative_to(SITE)


def build(archive=None):
    items = catalog_items()
    descriptions = {item['id']: item['summaries'] for item in items}
    assets = ['index.html', 'style.css', 'site.js', 'anton.woff2', 'anton-license.txt',
              'icons/Backstage.webp', 'catalog.json', 'descriptions.json']
    for name, entry in descriptions.items():
        path = icon(name)
        if path:
            assets.append(path)
        for lang in LANGS:
            if not entry.get(lang):
                print('Missing translation:', name, lang)
    version = re.search(r'<key>CFBundleShortVersionString</key><string>(\d+\.\d+\.\d+)</string>',
                        (ROOT / 'script/build_and_run.sh').read_text())[1]
    catalog = dict(version=version, apps=list(descriptions), items=items)
    for file, data in [('catalog', catalog), ('descriptions', descriptions)]:
        (SITE / (file + '.json')).write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    if archive:
        with zipfile.ZipFile(archive, 'x', zipfile.ZIP_DEFLATED) as output:
            for path in assets:
                output.write(SITE / path, str(path))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--zip', type=Path)
    build(parser.parse_args().zip)
