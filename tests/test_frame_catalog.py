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

    def test_inheritance_case_and_visible_lua_names(self):
        with tempfile.TemporaryDirectory() as working:
            root = Path(working).resolve()
            addon = root / "Blizzard_BarbershopUI"
            addon.mkdir()
            (addon / "Blizzard_BarberShopUI.toc").write_text("Panel.xml\nPanel.lua\n")
            (addon / "Panel.xml").write_text(
                '<Ui><Frame virtual="true" name="Base" inherits="Child"><Frames>'
                '<EditBox name="$parentEditBox"/><Button parentKey="Close"/>'
                '<Frame name="Unrelated"/></Frames></Frame>'
                '<Frame virtual="true" name="Child" inherits="Base"/>'
                '<Frame name="PanelType" intrinsic="true"><Frames><Frame parentKey="Page" inherits="Base"/>'
                '</Frames></Frame><PanelType name="ChatFrame1" inherits="Child"/>'
                '<MovieFrame name="MovieFrame"/></Ui>'
            )
            (addon / "Panel.lua").write_text(
                'CreateFrame("FRAME", "BackpackTokenFrame", UIParent)\n'
                'CreateFrame("Frame", "TestWindow")\nCreateFrame("Frame", "DispatcherFrame")'
            )
            self.assertEqual(set(collect(root)), {
                "ChatFrame1", "ChatFrame1EditBox", "ChatFrame1.Close", "ChatFrame1.Page", "ChatFrame1.Page.Close",
                "MovieFrame", "BackpackTokenFrame", "TestWindow",
            })
