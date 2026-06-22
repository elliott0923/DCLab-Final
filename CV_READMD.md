# Bullpen iPad Capture to FPGA Workflow

This document records the working flow for:

```text
iPad Bullpen image -> OpenCV area map -> Nios firmware header -> FPGA solver -> VGA result
```

## What Was Fixed

- The old `nios2-terminal` text paste path was unreliable. It could start receiving bytes but fail to receive the full `BMAP` command.
- The working path now embeds the captured iPad map into a generated Nios header:

```text
Bullpen/live_area_map_auto_grid.json
    -> DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/bullpen_generated_map.h
    -> rebuilt Nios ELF
    -> Nios auto-submits the map to FPGA after boot
```

- The FPGA host-map receiver in `BullpenUsbMouseCore.sv` was changed to use `host_toggle` changes as the receive strobe:

```verilog
assign host_strobe = host_valid && (host_toggle != host_toggle_d);
```

This is more reliable than only detecting the rising edge of `host_valid`.

## Board Switches

Before running the flow:

```text
SW16 = 1   // VGA uses the host/iPad map
SW17 = 0   // USB mouse play mode
```

`KEY0` resets the FPGA/Nios system.
`KEY2` starts the solver and shows the solution.

## Full Command Flow

Run these commands in **Nios II Command Shell**.

### 1. Go To Project Root

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS
```

### 2. Capture The iPad Map

```bash
python Bullpen/opencv_fpga_capture.py --camera 0 --width 640 --height 480 --auto-grid --map-only --once --save-map Bullpen/live_area_map_auto_grid.json --save-debug Bullpen/live_debug_auto_grid.jpg
```

Expected useful output:

```text
Auto grid rectangle: ...
area_map nibble row-major: ...
Saved area map JSON: Bullpen/live_area_map_auto_grid.json
```

Check `Bullpen/live_debug_auto_grid.jpg` if the VGA map looks wrong. The numbers/colors in that image show what OpenCV detected.

### 3. Generate The Nios Map Header

```bash
python Bullpen/generate_nios_map_header.py --map-json Bullpen/live_area_map_auto_grid.json
```

Expected output:

```text
[nios-map] wrote DE2_115_NIOS_HOST_MOUSE_VGA\software\DE2_115_NIOS_HOST_MOUSE_VGA\bullpen_generated_map.h
[nios-map] area: ...
```

### 4. Rebuild The Nios ELF

```bash
cd DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA
make DISABLE_STACKREPORT=1
```

Expected success line:

```text
[DE2_115_NIOS_HOST_MOUSE_VGA build complete]
```

### 5. Download And Run The ELF

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS
nios2-download -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf
nios2-terminal
```

Expected Nios terminal messages:

```text
[BULLPEN HOST] Auto generated-map submit enabled.
[BULLPEN HOST] Area: ...
[BULLPEN HOST] Auto-submitting generated 10x10 map now.
[BULLPEN HOST] Loaded 10x10 map. Press KEY2 to start solver.
```

At this point the FPGA has received the iPad map, but the solution is still hidden.

Use the USB mouse connected to the FPGA:

```text
First click on a square = place a bull
Second click on the same square = remove that bull
KEY2 = start solver and show the solution on VGA
```

## VGA Status Bar

The top strip on VGA indicates solver state:

```text
Yellow = solver busy
Green  = solver done and SAT
Red    = solver done and UNSAT
```

The VGA area colors are not expected to match the iPad colors exactly. OpenCV renumbers detected regions to area IDs `0..9`, and the FPGA renderer uses its own fixed color palette.

## Useful LED Status

In the Nios host design, `LEDR` is packed as:

```text
LEDR17 = solver_done_seen
LEDR16 = solver_unsat
LEDR15 = host_map_loaded
LEDR14 = SW17 host mode
LEDR13 = SW16 use host map
LEDR12 = host_rx_seen
LEDR11 = host_solve_seen
LEDR10 = mouse left button
```

Good transmission signs:

```text
LEDR15 = 1   // 100 map cells loaded
LEDR12 = 1   // FPGA saw host receive traffic
LEDR14 = 0   // USB mouse mode, SW17 is OFF
LEDR13 = 1   // VGA uses the iPad map, SW16 is ON
```

## If The Displayed Map Looks Wrong

1. Open `Bullpen/live_debug_auto_grid.jpg`.
2. Confirm the 10x10 grid is aligned with the iPad board.
3. Confirm the printed area numbers match the intended region shapes.
4. If the grid is shifted, rerun capture or use a fixed grid:

```bash
python Bullpen/opencv_fpga_capture.py --camera 0 --width 640 --height 480 --fixed-grid 233,126,174,232 --map-only --once --save-map Bullpen/live_area_map_auto_grid.json --save-debug Bullpen/live_debug_auto_grid.jpg
```

Then repeat header generation, `make`, `nios2-download`, and `nios2-terminal`.

## Important Files

```text
Bullpen/opencv_fpga_capture.py
Bullpen/generate_nios_map_header.py
Bullpen/live_area_map_auto_grid.json
Bullpen/live_debug_auto_grid.jpg
DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/bullpen_generated_map.h
DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.c
01_RTL/DE2_115/BullpenUsbMouseCore.sv
01_RTL/DE2_115/BullpenVgaRenderer.sv
```
