"""Offline logic tests for AutoMountGear.

Runs the real AutoMountGear.lua inside a Lua runtime (lupa) against a mocked
WoW API (tests/mock.lua). UI layout is not covered, only a smoke test that
building the window does not error. Verify the UI in-game.

    pip install lupa
    python tests/run_tests.py
"""
import re
import sys
import unittest
from pathlib import Path

from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parent.parent
ADDON_LUA = ROOT / "AutoMountGear.lua"
MOCK_LUA = Path(__file__).resolve().parent / "mock.lua"

CARROT = 11122
OLD_TRINKET = 2001
OTHER_TRINKET = 2002
HELM = 3001
TRINKET0, TRINKET1, HEAD = 13, 14, 1


class Env:
    """One Lua runtime with the mock loaded and the addon started."""

    def __init__(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(MOCK_LUA.read_text(encoding="utf-8"))
        self.g = self.lua.globals()
        self.m = self.g.mock
        self.m.define(CARROT, "Carrot on a Stick", "INVTYPE_TRINKET")
        self.m.define(OLD_TRINKET, "Old Trinket", "INVTYPE_TRINKET")
        self.m.define(OTHER_TRINKET, "Other Trinket", "INVTYPE_TRINKET")
        self.m.define(HELM, "Old Helm", "INVTYPE_HEAD")
        self.load_addon()

    def load_addon(self):
        loader = self.lua.eval(
            'function(src) local f = assert(load(src, "@AutoMountGear.lua"));'
            ' return f("AutoMountGear") end'
        )
        loader(ADDON_LUA.read_text(encoding="utf-8"))
        self.m.fire("ADDON_LOADED", "AutoMountGear")

    def reload(self):
        """Like /reload: new addon chunk, same saved variables and game state."""
        self.m.clear_timers()
        self.load_addon()

    def start(self):
        """Enter the world; lets the addon record the current mount state."""
        self.m.fire("PLAYER_ENTERING_WORLD")
        self.m.advance(1.1)

    def mount(self):
        self.m.set_mounted(True)
        self.m.advance(0.6)

    def dismount(self):
        self.m.set_mounted(False)
        self.m.advance(0.6)

    def printed(self):
        return [self.m.printed[i] for i in range(1, len(self.m.printed) + 1)]


def carrot_setup(env, slot=TRINKET1):
    """Old trinket worn in `slot`, carrot in the bags and picked for `slot`."""
    env.m.wear(slot, OLD_TRINKET)
    env.m.give(CARROT)
    env.m.pick(slot, CARROT)


class MountCycle(unittest.TestCase):
    def setUp(self):
        self.env = Env()
        self.m = self.env.m

    def test_defaults_after_load(self):
        db = self.env.g.AutoMountGearDB
        self.assertTrue(db.enabled)
        self.assertIsNotNone(db.items)

    def test_equip_on_mount_restore_on_dismount(self):
        carrot_setup(self.env)
        self.env.start()

        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), CARROT)
        self.assertEqual(self.m.prev(TRINKET1), OLD_TRINKET)
        self.assertTrue(self.m.in_bags(OLD_TRINKET))

        self.env.dismount()
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertTrue(self.m.in_bags(CARROT))
        self.assertFalse(self.m.has_prev())
        self.assertEqual(self.env.printed(), [])  # no failure messages

    def test_unpicked_slots_untouched(self):
        carrot_setup(self.env)
        self.m.wear(HEAD, HELM)
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(HEAD), HELM)
        self.assertIsNone(self.m.prev(HEAD))
        self.env.dismount()
        self.assertEqual(self.m.worn(HEAD), HELM)

    def test_remount_keeps_original_prev(self):
        carrot_setup(self.env)
        self.env.start()
        self.env.mount()
        self.m.set_mounted(False)
        self.m.set_mounted(True)  # flicker without a Check in between
        self.env.m.advance(0.6)
        self.assertEqual(self.m.prev(TRINKET1), OLD_TRINKET)

    def test_disabled_does_nothing(self):
        carrot_setup(self.env)
        self.env.lua.execute("AutoMountGearDB.enabled = false")
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(self.m.has_prev())

    def test_no_picks_does_nothing(self):
        self.m.wear(TRINKET1, OLD_TRINKET)
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(self.m.has_prev())

    def test_item_missing_is_skipped_silently(self):
        self.m.wear(TRINKET1, OLD_TRINKET)
        self.m.pick(TRINKET1, 999)  # not owned, no item info
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(any("item 999" in line for line in self.env.printed()))

    def test_item_already_worn_elsewhere_swaps_slots(self):
        # Carrot worn in trinket 2, picked for trinket 1: the two trinkets swap
        self.m.wear(TRINKET0, OLD_TRINKET)
        self.m.wear(TRINKET1, CARROT)
        self.m.pick(TRINKET0, CARROT)
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET0), CARROT)
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)  # not left empty
        self.assertFalse(self.m.in_bags(OLD_TRINKET))
        self.env.dismount()
        # Everything is back where it started
        self.assertEqual(self.m.worn(TRINKET0), OLD_TRINKET)
        self.assertEqual(self.m.worn(TRINKET1), CARROT)
        self.assertEqual(self.env.printed(), [])

    def test_slot_empty_before_mount_is_emptied_again(self):
        self.m.give(CARROT)
        self.m.pick(TRINKET1, CARROT)  # nothing worn in trinket 2
        self.env.start()
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), CARROT)
        self.assertEqual(self.m.prev(TRINKET1), False)
        self.env.dismount()
        self.assertIsNone(self.m.worn(TRINKET1))
        self.assertTrue(self.m.in_bags(CARROT))
        self.assertFalse(self.m.has_prev())
        self.assertEqual(self.env.printed(), [])

    def test_empty_slot_not_emptied_if_player_changed_it(self):
        self.m.give(CARROT)
        self.m.give(OTHER_TRINKET)
        self.m.pick(TRINKET1, CARROT)
        self.env.start()
        self.env.mount()
        self.m.wear(TRINKET1, OTHER_TRINKET)  # player swapped manually
        self.env.dismount()
        self.assertEqual(self.m.worn(TRINKET1), OTHER_TRINKET)

    def test_empty_slot_with_full_bags_keeps_item_and_warns(self):
        self.m.give(CARROT)
        self.m.pick(TRINKET1, CARROT)
        self.env.start()
        self.env.mount()
        # fill every bag slot
        for n in range(200, 200 + 5 * 16):
            self.m.give(n)
        self.env.dismount()
        self.assertEqual(self.m.worn(TRINKET1), CARROT)
        self.assertTrue(any("could not equip" in l for l in self.env.printed()))


class Combat(unittest.TestCase):
    def setUp(self):
        self.env = Env()
        self.m = self.env.m
        carrot_setup(self.env)
        self.env.start()

    def test_mount_in_combat_waits_for_combat_end(self):
        self.m.set_combat(True)
        self.env.mount()
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)  # mock raises if swapped
        self.assertFalse(self.m.has_prev())

        self.m.set_combat(False)
        self.m.fire("PLAYER_REGEN_ENABLED")
        self.assertEqual(self.m.worn(TRINKET1), CARROT)

    def test_dismount_in_combat_waits_for_combat_end(self):
        self.env.mount()
        self.m.set_combat(True)
        self.env.dismount()
        self.assertEqual(self.m.worn(TRINKET1), CARROT)

        self.m.set_combat(False)
        self.m.fire("PLAYER_REGEN_ENABLED")
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)


class Casting(unittest.TestCase):
    """Right-clicking a mining node dismounts and starts the cast at once."""

    def setUp(self):
        self.env = Env()
        self.m = self.env.m
        carrot_setup(self.env)
        self.env.start()
        self.env.mount()

    def test_restore_waits_for_cast_to_finish(self):
        self.m.set_casting(True)
        self.env.dismount()
        self.m.advance(30)  # longer than the retry limit would last
        self.assertEqual(self.m.worn(TRINKET1), CARROT)
        self.assertTrue(self.m.has_prev())

        self.m.set_casting(False)
        self.m.advance(1.1)
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(self.m.has_prev())
        self.assertEqual(self.env.printed(), [])

    def test_refused_swap_is_retried(self):
        self.m.set_refuse(True)
        self.env.dismount()
        self.assertTrue(self.m.has_prev())
        self.m.set_refuse(False)
        self.m.advance(2)
        self.assertEqual(self.m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(self.m.has_prev())

    def test_retries_stop_and_warn_once(self):
        self.m.set_refuse(True)
        self.env.dismount()
        self.m.advance(30)
        self.assertEqual(sum("could not equip" in l for l in self.env.printed()), 1)
        self.assertTrue(self.m.has_prev())  # kept for the next mount cycle


class Persistence(unittest.TestCase):
    def test_missed_restore_happens_on_next_login(self):
        env = Env()
        m = env.m
        carrot_setup(env)
        env.start()
        env.mount()
        self.assertEqual(m.worn(TRINKET1), CARROT)

        # Dismounted while the addon was not looking, then /reload
        m.set_mounted(False)
        env.reload()
        self.assertTrue(m.has_prev())  # survived the reload
        env.start()
        self.assertEqual(m.worn(TRINKET1), OLD_TRINKET)
        self.assertFalse(m.has_prev())

    def test_reload_while_mounted_does_not_clobber_prev(self):
        env = Env()
        m = env.m
        carrot_setup(env)
        env.start()
        env.mount()
        m.set_mounted(True)
        env.reload()
        env.start()  # still mounted: nothing to do
        self.assertEqual(m.prev(TRINKET1), OLD_TRINKET)
        env.dismount()
        self.assertEqual(m.worn(TRINKET1), OLD_TRINKET)


class Slash(unittest.TestCase):
    def setUp(self):
        self.env = Env()
        self.slash = self.env.g.SlashCmdList.AUTOMOUNTGEAR

    def test_language_switch_is_saved(self):
        self.slash("lang da")
        self.assertEqual(self.env.g.AutoMountGearDB.lang, "da")
        self.slash("lang en")
        self.assertEqual(self.env.g.AutoMountGearDB.lang, "en")

    def test_minimap_toggle(self):
        db = self.env.g.AutoMountGearDB
        self.assertFalse(db.hideMinimap)
        self.slash("minimap")
        self.assertTrue(db.hideMinimap)
        self.slash("minimap")
        self.assertFalse(db.hideMinimap)

    def test_window_builds_and_toggles(self):
        self.slash("")   # builds the window and shows it
        self.slash("")   # hides it again
        self.slash("debug")


class SourceChecks(unittest.TestCase):
    src = ADDON_LUA.read_text(encoding="utf-8")

    def test_syntax(self):
        lua = LuaRuntime(unpack_returned_tuples=True)
        ok, err = lua.eval(
            "function(s) local f, e = load(s, '@AutoMountGear.lua'); return f ~= nil, e end"
        )(self.src)
        self.assertTrue(ok, err)

    def test_languages_have_same_keys(self):
        en = self.src.split("  en = {", 1)[1].split("  da = {", 1)[0]
        da = self.src.split("  da = {", 1)[1].split("\n}\n", 1)[0]
        for indent in (4, 6):  # strings, then the nested slot names
            pat = re.compile(r"^ {%d}(\w+)\s*=" % indent, re.M)
            self.assertEqual(set(pat.findall(en)), set(pat.findall(da)),
                             f"en/da keys differ at indent {indent}")

    def test_every_slot_has_a_name_in_every_language(self):
        keys = re.findall(r'\{ key = "(\w+)"', self.src)
        self.assertEqual(len(keys), 19)
        en = self.src.split("  en = {", 1)[1].split("  da = {", 1)[0]
        da = self.src.split("  da = {", 1)[1]
        for key in keys:
            self.assertRegex(en, rf"\b{key}\s*=")
            self.assertRegex(da, rf"\b{key}\s*=")

    def test_does_not_use_equipitembyname(self):
        # Silently does nothing in WoW: Forever when called from this addon
        code = "\n".join(l for l in self.src.splitlines() if not l.strip().startswith("--"))
        self.assertNotIn("EquipItemByName", code)

    def test_toc_matches(self):
        toc = (ROOT / "AutoMountGear.toc").read_text(encoding="utf-8")
        self.assertRegex(toc, r"(?m)^## Interface: \d+$")  # single number only
        self.assertIn("AutoMountGear.lua", toc)
        self.assertIn("SavedVariablesPerCharacter: AutoMountGearDB", toc)


if __name__ == "__main__":
    result = unittest.main(exit=False, verbosity=1).result
    sys.exit(0 if result.wasSuccessful() else 1)
