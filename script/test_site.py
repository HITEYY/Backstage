import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from unittest import mock

spec = importlib.util.spec_from_file_location('backstage_site', Path(__file__).with_name('site.py'))
site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(site)


class SiteTests(unittest.TestCase):
    def test_catalog_parity(self):
        apps = site.products()
        catalog = json.loads((site.SITE / 'catalog.json').read_text())
        self.assertEqual(catalog['apps'], list(apps))
        self.assertEqual(json.loads((site.SITE / 'descriptions.json').read_text()), apps)
        for name, values in apps.items():
            self.assertTrue(all(values.get(lang) for lang in site.LANGS), name)
            self.assertTrue((site.SITE / 'icons' / (name + '.webp')).is_file(), name)

    def test_category_requires_all_languages(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            (folder / 'Product.swift').write_text(
                'Product(id: "Example", bundleID: nil, category: "예시", summary: "설명")')
            (folder / 'PortalStringsTable.swift').write_text('예시|Example|例|例|例|Beispiel|Exemple|Ejemplo|')
            with mock.patch.object(site, 'MODELS', folder):
                with self.assertRaisesRegex(ValueError, 'Missing category'):
                    site.products()

    def test_new_product_included_in_archive(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            (folder / 'icons').mkdir()
            for asset in ['index.html', 'style.css', 'site.js', 'anton.woff2', 'anton-license.txt',
                          'icons/Backstage.webp', 'icons/Example.webp', 'private.txt']:
                (folder / asset).touch()
            (folder / 'Product.swift').write_text(
                'Product(id: "Example", bundleID: "test", category: "예시", summary: "설명")')
            (folder / 'PortalStringsTable.swift').write_text('예시|Example|例|例|例|Beispiel|Exemple|Ejemplo|Пример\n설명|Example|例|例|例|Beispiel|Exemple|Ejemplo|Пример')
            archive = folder / 'sample.zip'
            with mock.patch.object(site, 'MODELS', folder), mock.patch.object(site, 'SITE', folder):
                site.build(archive)
            with zipfile.ZipFile(archive) as output:
                self.assertEqual(json.loads(output.read('catalog.json'))['apps'], ['Example'])
                self.assertIn('icons/Example.webp', output.namelist())
                self.assertNotIn('private.txt', output.namelist())


if __name__ == '__main__':
    unittest.main()
