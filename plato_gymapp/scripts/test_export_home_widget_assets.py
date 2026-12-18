"""Reject drift between packaged widget resources and Plato's source design/i18n."""
from pathlib import Path
import shutil
import tempfile
import unittest
import export_home_widget_assets as exporter


class WidgetAssetConsistencyTest(unittest.TestCase):
    def test_packaged_resources_match_the_authoritative_sources(self):
        source_main, source_out = exporter.MAIN, exporter.OUT
        with tempfile.TemporaryDirectory(prefix='plato-widget-assets-') as temp:
            try:
                exporter.MAIN = Path(temp)
                exporter.OUT = Path(temp) / 'assets/home_widgets'
                for folder in ('assets/home_widgets', 'res/font', 'res/layout-v26', 'res/layout', 'res/drawable'):
                    (exporter.MAIN / folder).mkdir(parents=True, exist_ok=True)
                for relative in ('assets/home_widgets/Roboto.ttf', 'res/font/plato_widget_roboto.ttf', 'res/layout-v26/plato_streak_widget.xml'):
                    shutil.copyfile(source_main / relative, exporter.MAIN / relative)
                exporter.generate()
                generated = sorted(p for p in exporter.MAIN.rglob('*') if p.is_file())
                self.assertGreaterEqual(len(generated), 16)
                for path in generated:
                    relative = path.relative_to(exporter.MAIN)
                    self.assertEqual(path.read_bytes(), (source_main / relative).read_bytes(), str(relative))
            finally:
                exporter.MAIN, exporter.OUT = source_main, source_out


if __name__ == '__main__':
    unittest.main()
