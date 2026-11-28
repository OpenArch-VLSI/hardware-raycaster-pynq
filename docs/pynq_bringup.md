# PYNQ-Z2 bring-up notes

Use the PYNQ controller to send keyboard and gamepad input to the raycaster. The processing system runs Python. The FPGA reads its control word and draws the game.

## 1. Prepare the files

With the board powered off, insert a prepared PYNQ microSD card and select SD boot. Connect a USB keyboard, an optional gamepad and a monitor on HDMI TX. Power on and open a board terminal, for example through Jupyter. The controller requires a keyboard with W, A, S and D for normal play.

Place these three files together in one folder on the board.

| Name on the board | Where to get it |
| --- | --- |
| `hardware-raycaster-pynq.bit` | The game bitstream from the main Vivado build |
| `hardware-raycaster-pynq.hwh` | The `ps_subsys.hwh` hardware handoff from that same build, renamed to match the bitstream |
| `pynq_controller.py` | The Python script at the repository root |

The main build's XSA export includes the bitstream and handoff. Use a matching pair with a nine-bit output on `axi_gpio_0`. The handoff in this checkout gives the GPIO base address as `0x41200000`. The script reads the GPIO instance name from the handoff when it starts.

## 2. Check the input devices

In the terminal, change to the folder containing the three files and run the commands one at a time. Stop each check with Ctrl+C.

```sh
python3 pynq_controller.py --check
python3 pynq_controller.py --pad-check
```

The first check prints W, A, S and D key events. The second prints gamepad button names and axis values as you move the controls. You can use either check before loading the overlay.

## 3. Play

Centre the sticks and release the trigger before starting. The controller records the resting values at startup. Run `python3 pynq_controller.py` to load the overlay. It combines the keyboard and gamepad states and writes changed words to GPIO channel 1. Ctrl+C exits and the cleanup code attempts to clear the input word.

| Bit | Action | Keyboard | Gamepad input | Board input |
| --- | --- | --- | --- | --- |
| 0 | Forward | W | Left stick up (`ABS_Y` below rest) | BTN0 |
| 1 | Backward | S | Left stick down (`ABS_Y` above rest) | BTN1 |
| 2 | Rotate left | A | Right stick left (`ABS_Z` below rest) | BTN2 |
| 3 | Rotate right | D | Right stick right (`ABS_Z` above rest) | BTN3 |
| 4 | Sprint forward | Left Shift | R2 (`BTN_TR2` or `ABS_RY` more than 64 above rest) | — |
| 5 | Toggle third person | V | `BTN_NORTH` | — |
| 6 | Strafe left | — | L1 (`BTN_WEST`) | SW0 |
| 7 | Strafe right | — | R1 (`BTN_Z`) | SW1 |
| 8 | Select third person and toggle the front/rear orbit target | C | `BTN_EAST` | — |

Start at (30.5, 15.5), facing along negative X. Look for the grass floor, textured walls, round mini-map and the FPS and position panel. Press V to show the player sprite. Press C to watch the camera swing around the player. The camera uses the player's position when its proposed cell is blocked or outside the map.

## 4. Troubleshooting

| Symptom | What to check |
| --- | --- |
| Keyboard check reports a permission error | Retry with `sudo python3 pynq_controller.py --check`. If the script reports a missing module, install `evdev` in the Python environment used on the board. |
| Gamepad is missing or a button moves the wrong way | Use `--pad-check` and compare the reported codes with the table. Restart with the controls at rest to resample their centres. |
| Missing overlay files or GPIO | Check the two filenames, their folder alongside the script and the GPIO configuration in the matching handoff. |
| Board inputs work but USB input does not | Check the keyboard events first, then run normal mode and look for the GPIO instance and address printed at startup. |
| No picture | Check LED0 for clock lock. Try the diagnostic colour-bar build on the same monitor input. |
| Windows network link is unclear | Run `tools/windows/check_link.ps1` from the repository root. Supply `-TargetIp` with the address assigned to your board. The script's default ping target is `192.168.2.99`. |
