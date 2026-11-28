import asyncio
import os
import sys
import types
import unittest
import xml.etree.ElementTree as ET
from unittest import mock


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
import pynq_controller as controller

HWH_COPY = os.path.join(ROOT, 'raycaster_overlay', 'hardware-raycaster-pynq.hwh')


class FakeEcodes:
    EV_KEY = 1
    EV_ABS = 3
    KEY_W = 17
    KEY_A = 30
    KEY_S = 31
    KEY_D = 32
    KEY_LEFTSHIFT = 42
    KEY_V = 47
    KEY_C = 46
    ABS_X = 0
    ABS_Y = 1
    ABS_Z = 2
    ABS_RX = 3
    ABS_RY = 4
    BTN_EAST = 305
    BTN_NORTH = 307
    BTN_WEST = 308
    BTN_Z = 309
    BTN_TR2 = 313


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
    def test_keyboard_detection_requires_wasd(self):
        ec = FakeEcodes
        incomplete = FakeDevice('event0', [ec.KEY_W, ec.KEY_A])
        complete = FakeDevice('event1', [ec.KEY_W, ec.KEY_A, ec.KEY_S, ec.KEY_D])
        devices = {dev.path: dev for dev in (incomplete, complete)}
        fake = types.SimpleNamespace(ecodes=ec, list_devices=lambda: list(devices),
                                     InputDevice=devices.__getitem__)
        self.assertIs(controller.find_keyboard(fake), complete)
        self.assertTrue(incomplete.closed)

    def test_permission_error_is_actionable(self):
        fake = types.SimpleNamespace(ecodes=FakeEcodes, list_devices=lambda: ['event0'],
                                     InputDevice=mock.Mock(side_effect=PermissionError('denied')))
        with self.assertRaisesRegex(controller.ControllerError, 'Run this script with sudo'):
            controller.find_keyboard(fake)

    def test_hwh_supplies_expected_gpio_instance_and_address(self):
        hwh = """<MODULE INSTANCE="axi_gpio_0" MODTYPE="axi_gpio">
          <PARAMETER NAME="C_BASEADDR" VALUE="0x41200000"/>
          <PARAMETER NAME="C_GPIO_WIDTH" VALUE="9"/>
        </MODULE>"""
        with mock.patch('builtins.open', mock.mock_open(read_data=hwh)):
            self.assertEqual(controller.read_gpio_identity('sample.hwh'), ('axi_gpio_0', '0x41200000'))

    @unittest.skipUnless(os.path.isfile(HWH_COPY), 'local hardware handoff unavailable')
    def test_local_hwh_matches_expected_gpio(self):
        self.assertEqual(controller.read_gpio_identity(HWH_COPY), ('axi_gpio_0', '0x41200000'))
        gpio = ET.parse(HWH_COPY).find(".//MODULE[@INSTANCE='axi_gpio_0']")
        width = gpio.find(".//PARAMETER[@NAME='C_GPIO_WIDTH']")
        self.assertEqual(width.get('VALUE'), '9')

    def test_overlay_files_require_matching_project_filenames(self):
        directory = 'overlay'
        bit_path = os.path.join(directory, 'hardware-raycaster-pynq.bit')
        hwh_path = os.path.join(directory, 'hardware-raycaster-pynq.hwh')
        available = {bit_path}
        with mock.patch.object(os.path, 'isfile', side_effect=available.__contains__):
            with self.assertRaisesRegex(controller.ControllerError, 'hardware-raycaster-pynq.hwh'):
                controller.overlay_files(directory)
            available.add(hwh_path)
            self.assertEqual(controller.overlay_files(directory), (bit_path, hwh_path))

    def test_gpio_lookup_uses_hwh_instance(self):
        gpio = object()
        overlay = types.SimpleNamespace(axi_gpio_0=gpio)
        self.assertIs(controller.get_gpio(overlay, 'axi_gpio_0'), gpio)

    def test_keyboard_bits(self):
        ec = FakeEcodes
        self.assertEqual(controller.key_map(types.SimpleNamespace(ecodes=ec)), {
            ec.KEY_W: 0, ec.KEY_S: 1, ec.KEY_A: 2, ec.KEY_D: 3,
            ec.KEY_LEFTSHIFT: 4, ec.KEY_V: 5, ec.KEY_C: 8,
        })
        self.assertEqual(controller.GPIO_MASK, 0x1FF)

    def test_gamepad_axes_and_trigger(self):
        ec = FakeEcodes
        centres = {ec.ABS_Y: 125, ec.ABS_Z: 132, ec.ABS_RY: 3}
        cases = [
            ({}, 0),
            ({ec.ABS_Y: 124}, 0x001), ({ec.ABS_Y: 126}, 0x002),
            ({ec.ABS_Z: 131}, 0x004), ({ec.ABS_Z: 133}, 0x008),
            ({ec.ABS_X: 0, ec.ABS_RX: 255}, 0),
            ({ec.ABS_RY: 67}, 0), ({ec.ABS_RY: 68}, 0x010),
            ({ec.ABS_Y: 0, ec.ABS_Z: 255, ec.ABS_RY: 255}, 0x019),
        ]
        for axes, expected in cases:
            with self.subTest(axes=axes):
                self.assertEqual(controller.pad_bits(axes, centres, set(), ec), expected)

    def test_gamepad_buttons(self):
        ec = FakeEcodes
        centres = {ec.ABS_Y: 128, ec.ABS_Z: 128, ec.ABS_RY: 0}
        for button, expected in [(ec.BTN_TR2, 0x010), (ec.BTN_NORTH, 0x020),
                                 (ec.BTN_WEST, 0x040), (ec.BTN_Z, 0x080), (ec.BTN_EAST, 0x100)]:
            with self.subTest(button=button):
                self.assertEqual(controller.pad_bits({}, centres, {button}, ec), expected)

    def test_gpio_writes_preserve_held_keys_across_gamepad_events(self):
        ec = FakeEcodes
        gpio = mock.Mock()

        async def exercise():
            holding_c = asyncio.Event()

            async def keyboard_events():
                yield types.SimpleNamespace(type=ec.EV_KEY, code=ec.KEY_C, value=1)
                holding_c.set()

            async def pad_events():
                await holding_c.wait()
                for value in (1, 0):
                    yield types.SimpleNamespace(type=ec.EV_KEY, code=ec.BTN_WEST, value=value)

            keyboard = types.SimpleNamespace(path='keyboard', name='keyboard', async_read_loop=keyboard_events)
            pad = types.SimpleNamespace(path='pad', name='pad', async_read_loop=pad_events,
                                        absinfo=lambda code: types.SimpleNamespace(value=0))
            await controller.run(keyboard, pad, gpio, ec)

        with mock.patch('builtins.print'):
            asyncio.run(exercise())
        self.assertEqual(gpio.channel1.write.call_args_list, [
            mock.call(0x100, 0x1FF), mock.call(0x140, 0x1FF), mock.call(0x100, 0x1FF),
        ])


if __name__ == '__main__':
    unittest.main()
