import tempfile
import unittest
from pathlib import Path

from tools.build_frame_catalog import collect


class FrameCatalogTests(unittest.TestCase):
    def test_forever_load_paths_and_frame_instances(self):
        with tempfile.TemporaryDirectory() as working:
            root = Path(working).resolve()
            addon = root / "Blizzard_Example"
            (addon / "Camelot").mkdir(parents=True)
            (addon / "Mainline").mkdir()
            (addon / "Blizzard_Example_Mainline.toc").write_text(
                "[Family]/Shared.xml\n[Game]/Panel.xml [AllowLoadGameType camelot]\n"
                "Retail.xml [ExcludeLoadGameType camelot]\n"
            )
            (addon / "Mainline/Shared.xml").write_text(
                '<Ui><Frame name="PanelType" intrinsic="true"/>'
                '<Frame name="ExampleTemplate" virtual="true"><Frames>'
                '<Frame name="TemplateChild"/></Frames></Frame></Ui>'
            )
            (addon / "Camelot/Panel.xml").write_text(
                '<Ui><PanelType name="Example"><Frames><Frame parentKey="Page"><Frames>'
                '<Button parentKey="Close"/></Frames></Frame><Button name="$parentButton"/>'
                '</Frames></PanelType><Script file="Panel.lua"/></Ui>'
            )
            (addon / "Camelot/Panel.lua").write_text('CreateFrame("Frame", "LiveFrame", UIParent)')
            (addon / "Retail.xml").write_text('<Ui><Frame name="Excluded"/></Ui>')
            entries = collect(root)
            self.assertEqual(set(entries), {"Example", "Example.Page", "Example.Page.Close", "ExampleButton", "LiveFrame"})
            self.assertEqual(entries["Example.Page.Close"], ("Blizzard_Example", "Blizzard_Example/Camelot/Panel.xml"))
            self.assertEqual(entries["LiveFrame"][1], "Blizzard_Example/Camelot/Panel.lua")
