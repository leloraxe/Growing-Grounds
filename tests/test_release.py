"""Distribution checks use temporary outputs; they never install or publish a mod."""
from pathlib import Path
import runpy
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

TOOLS = Path(__file__).resolve().parents[1]/'tools'
sys.path.insert(0, str(TOOLS))
import release


class ReleaseTests(unittest.TestCase):
    def test_inspection_does_not_build_or_require_runtime_download(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root/'tools').mkdir()
            script = root/'tools/release.py'
            shutil.copyfile(TOOLS/'release.py', script)
            runpy.run_path(str(script))
            self.assertFalse((root/'build').exists())

    def test_all_loaded_lua_and_dynamic_icons_must_ship(self):
        release.validate_sources(release.ROOT)
        for missing in ('src/ring.lua', 'assets/palbox-bonus.png', 'assets/torch-bonus.png',
                        'assets/settings-stand-panel.jpg'):
            with self.subTest(missing=missing), patch.object(
                    release, 'RUNTIME', [p for p in release.RUNTIME if p != missing]):
                with self.assertRaisesRegex(ValueError, 'Loaded at runtime'):
                    release.validate_sources(release.ROOT)

    def test_base_glyph_module_and_all_pictures_ship(self):
        pictures = sorted(p.relative_to(release.ROOT).as_posix() for p in (release.ROOT/'assets/glyphs').glob('*.png'))
        # 38 glyphs; 20 draw the game's own picture (src/glyph.lua, `game`; 16 Dec 2026), so 18 ship a file
        self.assertEqual(len(pictures), 18)
        for name in ['src/glyph.lua'] + pictures:
            with self.subTest(name=name):
                self.assertIn(name, release.RUNTIME)

    def test_card_pictures_are_128_px_and_ship(self):
        # the colour card's copies (tools/make_card_glyphs.sh): one per glyph, 128 x 128, shipped
        cards = sorted(p.relative_to(release.ROOT).as_posix() for p in (release.ROOT/'assets/glyphs/card').glob('*.png'))
        self.assertEqual(len(cards), 18)
        # each world picture has its card twin, by name: a new glyph picture needs tools/make_card_glyphs.sh run again
        self.assertEqual({p.name for p in (release.ROOT/'assets/glyphs').glob('*.png')},
                         {Path(name).name for name in cards})
        for name in cards:
            with self.subTest(name=name):
                self.assertIn(name, release.RUNTIME)
                head = (release.ROOT/name).read_bytes()[16:24]
                self.assertEqual(head, (128).to_bytes(4, 'big') + (128).to_bytes(4, 'big'))

    def test_allowlist_and_both_archive_formats_are_reproducible(self):
        with tempfile.TemporaryDirectory() as folder:
            build = Path(folder)
            first = release.build_release(build=build)
            before = {item['file']: (build/item['file']).read_bytes() for item in first['archives']}
            second = release.build_release(build=build)
            self.assertEqual(first, second)
            expected = set(release.RUNTIME+release.DOCS)
            for item in second['archives']:
                self.assertEqual((build/item['file']).read_bytes(), before[item['file']])
                with zipfile.ZipFile(build/item['file']) as z:
                    self.assertFalse(any(Path(n).suffix.lower() in {'.exe', '.dll', '.pyd', '.zip', '.py'}
                                         or '/backup/' in '/'+n or '/tools/' in '/'+n for n in z.namelist()))
                    if item['file'].endswith('-workshop.zip'):
                        self.assertEqual(set(z.namelist()), expected | {'Info.json', 'thumbnail.png'})
                    else:
                        self.assertEqual(set(z.namelist()), {'BaseRangeGrowth/'+n for n in expected})
            rules = release.workshop_info()['InstallRule']
            self.assertEqual([r.get('IsServer', False) for r in rules], [False, True])
            self.assertFalse(second['workshop_deployment_verified'])

    def test_perf_switch_is_a_lua_module_and_never_shipped(self):
        # src/perf.lua ships; the perf.txt switch file never does: the allowlist names no such file, and the
        # Workshop stage copies only allowlisted files, so a perf.txt in the mod folder is never packed.
        self.assertIn('src/perf.lua', release.RUNTIME)
        self.assertFalse(any(name.endswith('perf.txt') for name in release.RUNTIME))
        self.assertFalse(any(name.endswith('perf.txt') for name in release.DOCS))


if __name__ == '__main__':
    unittest.main()

