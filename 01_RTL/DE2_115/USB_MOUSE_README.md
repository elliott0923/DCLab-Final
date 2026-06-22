# USB Mouse Check Notes

The DE2-115 USB host port is not a raw mouse signal. It goes through the board USB OTG controller, so a working USB mouse path needs a USB host driver that performs enumeration and reads HID mouse reports.

Terasic's normal route is the `DE2_115_NIOS_HOST_MOUSE_VGA` demo. That design uses Nios II/software to talk to the USB controller and decode mouse packets.

## Files Added

- `DE2_115_MouseCheck.sv`
- `MousePointerCore.sv`
- `MouseVgaCheckRenderer.sv`
- existing `VgaSync.sv`

## Current Hardware Checker

`DE2_115_MouseCheck.sv` is an RTL-only VGA checker. It does **not** enumerate a USB mouse yet. It lets us test the cursor/rendering/click behavior before connecting a real USB host stack.

Temporary controls:

- `KEY0`: reset
- `KEY1`: move cursor left
- `KEY2`: move cursor right
- `KEY3`: move cursor up
- `SW[0]`: move cursor down
- `SW[1]`: left mouse button

When the left button is active, the center box changes color.

## Real USB Integration Point

Replace the temporary packet generator in `DE2_115_MouseCheck.sv` with HID reports from Nios/ISP1362:

```verilog
report_valid   <= usb_mouse_report_valid;
report_buttons <= usb_mouse_buttons;
report_dx      <= usb_mouse_dx;
report_dy      <= usb_mouse_dy;
```

Expected HID boot mouse report fields:

- `buttons[0]`: left button
- `dx`: signed 8-bit X movement
- `dy`: signed 8-bit Y movement

## Quartus Test File Set

For the temporary mouse/VGA checker, compile:

```text
01_RTL/DE2_115/DE2_115_MouseCheck.sv
01_RTL/DE2_115/VgaSync.sv
01_RTL/DE2_115/MousePointerCore.sv
01_RTL/DE2_115/MouseVgaCheckRenderer.sv
```

Set top-level entity to:

```text
DE2_115_MouseCheck
```

For actual USB mouse compatibility, the next required step is importing or rebuilding Terasic's Nios USB host mouse design and connecting its decoded HID packet output into `MousePointerCore`.
