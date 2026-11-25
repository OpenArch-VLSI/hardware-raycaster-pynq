import asyncio
import importlib
import os
import sys
import tempfile
import types
import unittest
from unittest import mock


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OVERLAY_DIR = os.path.join(ROOT, 'raycaster_overlay')
if OVERLAY_DIR not in sys.path:
    sys.path.insert(0, OVERLAY_DIR)


class FakeEcodes:
    EV_KEY = 1
    KEY_W = 17
    KEY_A = 30
    KEY_S = 31
    KEY_D = 32
    KEY_Q = 16
    KEY_E = 18


class FakeDevice:
    def __init__(self, path, codes=None):
        self.path = path
        self.name = path
        self._codes = codes or []
        self.closed = False

    def capabilities(self):
        return {FakeEcodes.EV_KEY: self._codes}

    def close(self):
        self.closed = True


class ControllerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.fake_evdev = types.ModuleType('evdev')
        cls.fake_evdev.ecodes = FakeEcodes
        cls.fake_evdev.InputDevice = lambda path: FakeDevice(path)
        cls.fake_evdev.list_devices = lambda: []
        cls.fake_pynq = types.ModuleType('pynq')
        cls.fake_pynq.__version__ = 'test-double'
        with mock.patch.dict(sys.modules, {'evdev': cls.fake_evdev, 'pynq': cls.fake_pynq}):
            cls.controller = importlib.import_module('pynq_controller')

    def test_capability_matching_accepts_all_required_keys_only(self):
        incomplete = FakeDevice('/dev/input/event0', [FakeEcodes.KEY_W, FakeEcodes.KEY_A])
        complete_codes = [FakeEcodes.KEY_W, FakeEcodes.KEY_A, FakeEcodes.KEY_S,
                          FakeEcodes.KEY_D, FakeEcodes.KEY_Q, FakeEcodes.KEY_E]
        complete = FakeDevice('/dev/input/event1', complete_codes)
        fake = types.SimpleNamespace(
            ecodes=FakeEcodes,
            list_devices=lambda: ['/dev/input/event0', '/dev/input/event1'],
            InputDevice=lambda path: incomplete if path.endswith('0') else complete,
        )
        self.assertIs(self.controller.find_keyboard(fake), complete)
        self.assertTrue(incomplete.closed)

    def test_permission_error_is_actionable(self):
        fake = types.SimpleNamespace(
            ecodes=FakeEcodes,
            list_devices=lambda: ['/dev/input/event0'],
            InputDevice=lambda path: (_ for _ in ()).throw(PermissionError('denied')),
        )
        with self.assertRaisesRegex(self.controller.ControllerError, 'Run this script with sudo'):
            self.controller.find_keyboard(fake)

    def test_hwh_supplies_expected_gpio_instance_and_address(self):
        hwh = os.path.join(OVERLAY_DIR, 'hardware-raycaster-pynq.hwh')
        self.assertEqual(self.controller.read_gpio_identity(hwh), ('axi_gpio_0', '0x41200000'))

    def test_overlay_files_require_matching_project_filenames(self):
        with tempfile.TemporaryDirectory() as directory:
            bit_path = os.path.join(directory, 'hardware-raycaster-pynq.bit')
            hwh_path = os.path.join(directory, 'hardware-raycaster-pynq.hwh')
            open(bit_path, 'wb').close()
            with self.assertRaisesRegex(self.controller.ControllerError, 'hardware-raycaster-pynq.hwh'):
                self.controller.overlay_files(directory)
            open(hwh_path, 'wb').close()
            self.assertEqual(self.controller.overlay_files(directory), (bit_path, hwh_path))

    def test_gpio_lookup_uses_hwh_instance(self):
        gpio = object()
        overlay = types.SimpleNamespace(axi_gpio_0=gpio)
        self.assertIs(self.controller.get_gpio(overlay, 'axi_gpio_0'), gpio)

    def test_key_mapping_preserves_existing_bit_order(self):
        self.assertEqual(self.controller.key_map(self.fake_evdev), {
            FakeEcodes.KEY_W: 0, FakeEcodes.KEY_S: 1, FakeEcodes.KEY_Q: 2,
            FakeEcodes.KEY_E: 3, FakeEcodes.KEY_A: 4, FakeEcodes.KEY_D: 5,
        })


if __name__ == '__main__':
    unittest.main()
