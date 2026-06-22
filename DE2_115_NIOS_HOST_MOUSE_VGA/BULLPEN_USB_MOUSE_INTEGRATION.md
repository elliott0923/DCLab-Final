# Bullpen USB Mouse Integration

This project now uses the Terasic Nios USB host demo as the mouse interface for the Bullpen game.

## Hardware Behavior

- The Nios system still enumerates the USB mouse through the DE2-115 USB host controller.
- Nios exports mouse data through the existing LED PIOs:
  - `LEDR[9:0]`: mouse X position, 0 to 639
  - `LEDR[10]`: left mouse button
  - `LEDG[8:0]`: mouse Y position, 0 to 479
- The FPGA top-level captures those PIO wires internally and drives the VGA connector with the Bullpen board.
- The Bullpen map is loaded from `01_RTL/DE2_115/BullpenMapRom.sv`.
- Click a cell with the left mouse button to toggle a player bull.
- Press `KEY2` to run `MaskedBullpenSolver` and show the solved board.
- Press `KEY0` to reset the Nios USB system and Bullpen game.

## Files Changed

- `DE2_115_NIOS_HOST_MOUSE_VGA.v`
  - Keeps `DE2_115_SOPC` for USB mouse host.
  - Routes Nios LED PIO outputs into Bullpen mouse inputs.
  - Replaces the demo VGA output with Bullpen VGA rendering.
- `software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.c`
  - Packs left-click into `LEDR[10]`.
- `DE2_115_NIOS_HOST_MOUSE_VGA.qsf`
  - Adds the Bullpen RTL files needed by Quartus.
- `../01_RTL/DE2_115/BullpenUsbMouseCore.sv`
  - Handles mouse cell selection, player board state, KEY2 solve, and VGA board output.

## Build And Run

Use the Nios II command shell, not plain Windows `cmd`.

From this folder:

```sh
cd /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA
quartus_sh --flow compile DE2_115_NIOS_HOST_MOUSE_VGA
cd software/DE2_115_NIOS_HOST_MOUSE_VGA
make clean
make
cd ../../demo_batch
quartus_pgm -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA.sof"
nios2-download -g ../software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf
nios2-terminal -c "USB-Blaster [USB-0]"
```

If `quartus_pgm` is not found, use the full path:

```sh
/cygdrive/c/altera/15.0/quartus/bin64/quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA.sof"
```

Exit `nios2-terminal` with `Ctrl-C`.
