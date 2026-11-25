import argparse
import asyncio
import os
import re
import sys

# Keyboard: key name -> bit in the 9-bit GPIO word
KEYBOARD_BITS = {
    "KEY_W": 0,            # forward
    "KEY_S": 1,            # backward
    "KEY_A": 2,            # rotate left
    "KEY_D": 3,            # rotate right
    "KEY_LEFTSHIFT": 4,    # sprint (forward)
    "KEY_V": 5,            # third-person toggle
    "KEY_C": 8,            # front view
}
REQUIRED_KEY_NAMES = ("KEY_W", "KEY_A", "KEY_S", "KEY_D")
GPIO_MASK = 0x1FF  # 9 bits; bits 6 and 7 are used by the gamepad only (strafe)

# Gamepad (PlayStation mode evdev codes)
PAD_STICK_DEADZONE = 0          # no threshold; the kernel's flat zone already ignores small noise
PAD_TRIGGER_THRESHOLD = 64      # right trigger must move this far from rest to sprint (0 to 255 scale)
PAD_BUTTON_BITS = {
    "BTN_TR2": 4,               # right trigger (digital): sprint, same as Shift
    "BTN_NORTH": 5,             # Xbox X: V (third-person toggle)
    "BTN_EAST": 8,              # Xbox B: C (front view)
    "BTN_WEST": 6,              # L1: strafe left (SW0 equivalent)
    "BTN_Z": 7,                 # R1: strafe right (SW1 equivalent)
}


class ControllerError(Exception):
    """An actionable controller startup error."""


def load_evdev():
    try:
        import evdev
    except ImportError as exc:
        raise ControllerError(
            "evdev is missing. Install it on the board with: pip3 install evdev (internet required)."
        ) from exc
    return evdev


def find_keyboard(evdev_module):
    required_codes = {getattr(evdev_module.ecodes, name) for name in REQUIRED_KEY_NAMES}
    try:
        for path in evdev_module.list_devices():
            try:
                device = evdev_module.InputDevice(path)
            except PermissionError as exc:
                raise ControllerError(
                    "Permission denied opening /dev/input. Run this script with sudo."
                ) from exc
            except OSError:
                continue
            try:
                capabilities = device.capabilities()
            except PermissionError as exc:
                device.close()
                raise ControllerError(
                    "Permission denied reading /dev/input. Run this script with sudo."
                ) from exc
            except OSError:
                device.close()
                continue
            key_codes = capabilities.get(evdev_module.ecodes.EV_KEY, [])
            if required_codes.issubset(set(key_codes)):
                return device
            device.close()
    except PermissionError as exc:
        raise ControllerError(
            "Permission denied listing /dev/input. Run this script with sudo."
        ) from exc
    return None


def find_gamepad(evdev_module):
    ec = evdev_module.ecodes
    for path in evdev_module.list_devices():
        try:
            device = evdev_module.InputDevice(path)
        except OSError:
            continue
        caps = device.capabilities(absinfo=False)
        keys = set(caps.get(ec.EV_KEY, []))
        axes = set(caps.get(ec.EV_ABS, []))
        if ec.BTN_SOUTH in keys and ec.ABS_X in axes and ec.ABS_Y in axes:
            return device
        device.close()
    return None


def overlay_files(script_dir):
    bit_path = os.path.join(script_dir, "hardware-raycaster-pynq.bit")
    hwh_path = os.path.join(script_dir, "hardware-raycaster-pynq.hwh")
    missing = [path for path in (bit_path, hwh_path) if not os.path.isfile(path)]
    if missing:
        raise ControllerError("Missing overlay file(s): " + ", ".join(missing))
    return bit_path, hwh_path


def read_gpio_identity(hwh_path):
    try:
        with open(hwh_path, "r", encoding="utf-8") as hwh_file:
            hwh_text = hwh_file.read()
    except OSError as exc:
        raise ControllerError("Could not read HWH file {}: {}".format(hwh_path, exc))
    modules = re.findall(r"<MODULE\b[^>]*>", hwh_text, flags=re.IGNORECASE)
    for module in modules:
        if re.search(r"MODTYPE\s*=\s*['\"]axi_gpio['\"]", module, re.IGNORECASE):
            instance_match = re.search(r"INSTANCE\s*=\s*['\"]([^'\"]+)['\"]", module, re.IGNORECASE)
            if not instance_match:
                continue
            instance = instance_match.group(1)
            tail = hwh_text[hwh_text.find(module) + len(module):]
            next_module = re.search(r"</MODULE>", tail, flags=re.IGNORECASE)
            block = tail[:next_module.start()] if next_module else tail
            address_match = re.search(
                r"<PARAMETER\b[^>]*NAME\s*=\s*['\"]C_BASEADDR['\"][^>]*VALUE\s*=\s*['\"]([^'\"]+)['\"]",
                block,
                flags=re.IGNORECASE,
            )
            width_match = re.search(
                r"<PARAMETER\b[^>]*NAME\s*=\s*['\"]C_GPIO_WIDTH['\"][^>]*VALUE\s*=\s*['\"](\d+)['\"]",
                block,
                flags=re.IGNORECASE,
            )
            if address_match and width_match and int(width_match.group(1)) >= 6:
                return instance, address_match.group(1)
    raise ControllerError("No AXI GPIO suitable for keyboard input was found in the HWH file.")


def get_gpio(overlay, instance_name):
    candidates = [overlay]
    for attr_name in ("ps_subsys_inst", "ps_subsys"):
        nested = getattr(overlay, attr_name, None)
        if nested is not None:
            candidates.append(nested)
    for candidate in candidates:
        gpio = getattr(candidate, instance_name, None)
        if gpio is not None:
            return gpio
    raise ControllerError(
        "Overlay loaded, but HWH GPIO instance {!r} was not exposed by PYNQ.".format(instance_name)
    )


def key_map(evdev_module):
    return {getattr(evdev_module.ecodes, name): bit for name, bit in KEYBOARD_BITS.items()}


def pad_bits(axes, centres, buttons, ec):
    """Convert the gamepad state into the same 9 bits used by the keyboard."""
    bits = 0
    dz = PAD_STICK_DEADZONE

    def stick(code, low_bit, high_bit):
        value = axes.get(code, centres[code])
        if value < centres[code] - dz:
            return 1 << low_bit
        if value > centres[code] + dz:
            return 1 << high_bit
        return 0

    bits |= stick(ec.ABS_Y, 0, 1)    # left stick up = forward (W), down = backward (S)
    # left stick left/right: not used
    bits |= stick(ec.ABS_Z, 2, 3)    # right stick left = rotate left (A), right = rotate right (D)
    # right stick up/down: not used
    # right trigger (ABS_RY, rests at 0) held past the threshold = sprint, same as Shift
    if ec.ABS_RY in axes and axes[ec.ABS_RY] > centres[ec.ABS_RY] + PAD_TRIGGER_THRESHOLD:
        bits |= 1 << 4
    for name, bit in PAD_BUTTON_BITS.items():
        if getattr(ec, name) in buttons:
            bits |= 1 << bit
    return bits


async def read_keyboard(device, state, ec, emit):
    mapping = key_map_from_ec(ec)
    async for event in device.async_read_loop():
        if event.type == ec.EV_KEY and event.code in mapping:
            bit = 1 << mapping[event.code]
            if event.value == 1:
                state["kb"] |= bit
            elif event.value == 0:
                state["kb"] &= ~bit
            emit()


async def read_gamepad(device, state, ec, emit):
    async for event in device.async_read_loop():
        if event.type == ec.EV_ABS:
            state["axes"][event.code] = event.value
            emit()
        elif event.type == ec.EV_KEY:
            if event.value == 1:
                state["buttons"].add(event.code)
            elif event.value == 0:
                state["buttons"].discard(event.code)
            emit()


def key_map_from_ec(ec):
    return {getattr(ec, name): bit for name, bit in KEYBOARD_BITS.items()}


async def run(keyboard, pad, gpio, ec):
    state = {"kb": 0, "axes": {}, "buttons": set(), "last": None}
    centres = {}
    if pad is not None:
        for code in (ec.ABS_Y, ec.ABS_Z, ec.ABS_RY):
            centres[code] = pad.absinfo(code).value
        state["axes"] = dict(centres)
        print("Gamepad rest values: left stick Y={} right stick X={} right trigger={}".format(
            centres[ec.ABS_Y], centres[ec.ABS_Z], centres[ec.ABS_RY]), flush=True)

    def emit():
        bits = state["kb"]
        if pad is not None:
            bits |= pad_bits(state["axes"], centres, state["buttons"], ec)
        bits &= GPIO_MASK
        if bits != state["last"]:
            gpio.channel1.write(bits, GPIO_MASK)
            state["last"] = bits

    print("Listening for keyboard events on {} at {}...".format(keyboard.name, keyboard.path), flush=True)
    tasks = [read_keyboard(keyboard, state, ec, emit)]
    if pad is not None:
        print("Listening for gamepad events on {} at {}...".format(pad.name, pad.path), flush=True)
        tasks.append(read_gamepad(pad, state, ec, emit))
    await asyncio.gather(*tasks)


def check_events(device, evdev_module):
    print("Checking W/A/S/D keyboard events. Press and release each key; Ctrl+C to stop.", flush=True)
    keycodes = {getattr(evdev_module.ecodes, name): name for name in REQUIRED_KEY_NAMES}
    for event in device.read_loop():
        if event.type == evdev_module.ecodes.EV_KEY and event.code in keycodes:
            action = "press" if event.value == 1 else "release" if event.value == 0 else "repeat"
            print("{} {}".format(keycodes[event.code], action), flush=True)


def pad_check(pad, ec):
    print("Gamepad check. Press buttons and move sticks; the board's name for each is shown. Ctrl+C to stop.",
          flush=True)
    for event in pad.read_loop():
        if event.type == ec.EV_KEY and event.value in (0, 1):
            name = ec.bytype[ec.EV_KEY].get(event.code, event.code)
            print("button {} {}".format(name, "press" if event.value == 1 else "release"), flush=True)
        elif event.type == ec.EV_ABS:
            name = ec.bytype[ec.EV_ABS].get(event.code, event.code)
            print("axis {} = {}".format(name, event.value), flush=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Send keyboard and gamepad state to the raycaster AXI GPIO.")
    parser.add_argument("--check", action="store_true", help="print keyboard events without loading the overlay")
    parser.add_argument("--pad-check", action="store_true", help="print gamepad button and axis events without loading the overlay")
    args = parser.parse_args(argv)
    keyboard = None
    pad = None
    gpio = None
    try:
        evdev_module = load_evdev()
        ec = evdev_module.ecodes
        if args.pad_check:
            pad = find_gamepad(evdev_module)
            if pad is None:
                raise ControllerError("No gamepad was found in /dev/input.")
            pad_check(pad, ec)
            return 0
        keyboard = find_keyboard(evdev_module)
        if keyboard is None:
            raise ControllerError("No keyboard with W, A, S, D keys was found in /dev/input.")
        if args.check:
            check_events(keyboard, evdev_module)
            return 0
        pad = find_gamepad(evdev_module)
        if pad is None:
            print("No gamepad found; running with the keyboard only.", flush=True)
        script_dir = os.path.dirname(os.path.abspath(__file__))
        bit_path, hwh_path = overlay_files(script_dir)
        gpio_name, gpio_address = read_gpio_identity(hwh_path)
        print("HWH keyboard GPIO: {} at {}".format(gpio_name, gpio_address), flush=True)
        try:
            import pynq
        except ImportError as exc:
            raise ControllerError("pynq is missing; run this script in the PYNQ Linux environment.") from exc
        print("Loading overlay {}...".format(bit_path), flush=True)
        try:
            overlay = pynq.Overlay(bit_path)
        except Exception as exc:
            raise ControllerError("Failed to load overlay: {}".format(exc)) from exc
        gpio = get_gpio(overlay, gpio_name)
        asyncio.run(run(keyboard, pad, gpio, ec))
        return 0
    except KeyboardInterrupt:
        print("\nExiting.", flush=True)
        return 0
    except ControllerError as exc:
        print("Error: {}".format(exc), file=sys.stderr)
        return 1
    except PermissionError as exc:
        print("Error: permission denied accessing /dev/input: {}. Run this script with sudo.".format(exc), file=sys.stderr)
        return 1
    finally:
        for device in (keyboard, pad):
            if device is not None:
                try:
                    device.close()
                except Exception:
                    pass
        if gpio is not None:
            try:
                gpio.channel1.write(0, GPIO_MASK)
            except Exception as exc:
                print("Warning: could not release all GPIO keys: {}".format(exc), file=sys.stderr)


if __name__ == "__main__":
    sys.exit(main())