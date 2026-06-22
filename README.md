# Final Project: Bullpen Solver on DE2-115

This project implements and tests a hardware solver for the **Bullpen** logic puzzle on the DE2-115 FPGA board.

## Bullpen Game

Bullpen is a 10x10 placement puzzle. A valid solution places bulls/cows on the board such that:

- each row has exactly 2 bulls
- each column has exactly 2 bulls
- each area/region has exactly 2 bulls
- no two bulls touch horizontally, vertically, or diagonally

The board area map is encoded as 100 cells, each cell using a 4-bit area ID.

## Current Goal

So far, the main goal is to test the Bullpen solver module on DE2-115 with VGA output:

1. Store a valid area map into SRAM after reset.
2. Press `KEY1` to read the map from SRAM and display the colored area map on VGA.
3. Press `KEY2` to run `MaskedBullpenSolver`.
4. Display the solved bull placement on the VGA board.

## Button Control

- `KEY0`: reset
- `KEY1`: read/show area map from SRAM
- `KEY2`: start solver

## LED Status

- `LEDG[0]`: map loaded
- `LEDG[1]`: solver busy
- `LEDG[2]`: solution valid
- `LEDG[3]`: solver reports UNSAT
- `LEDG[4]`: SRAM initialization done
- `LEDG[5]`: SRAM read busy

## Quartus Files for Current FPGA Test

For the first DE2-115 VGA solver test, include these files:

```text
01_RTL/DE2_115/DE2_115.sv
01_RTL/DE2_115/Debounce.sv
01_RTL/DE2_115/BullpenMapRom.sv
01_RTL/DE2_115/BullpenSramMapStore.sv
01_RTL/DE2_115/VgaSync.sv
01_RTL/DE2_115/BullpenVgaRenderer.sv
01_RTL/DE2_115/BullpenFpgaCore.sv
01_RTL/bullpen_masked_solver.v
```

Do **not** include `01_RTL/bullpen_solver.v` at the same time, because it defines the same module name as `bullpen_masked_solver.v`:

```verilog
module MaskedBullpenSolver
```

Also, `bullpen_top.v` and `mus_finding.v` are not needed for this first VGA solver test.

## Python Utilities

The `Bullpen/` directory contains Python scripts for solving and generating maps. In particular:

- `generate_area_map.py`: generates connected area maps and can search for unique-solution maps.
- `unique_16_area_maps.py`: generated set of 16 unique-solution area maps.

## Current Verification

The DE2-115 source set has been syntax-checked with local Icarus Verilog:

```powershell
tools\iverilog\bin\iverilog.exe -g2012 -o tools\downloads\de2_bullpen_check.vvp 01_RTL\DE2_115\DE2_115.sv 01_RTL\DE2_115\Debounce.sv 01_RTL\DE2_115\BullpenMapRom.sv 01_RTL\DE2_115\BullpenSramMapStore.sv 01_RTL\DE2_115\VgaSync.sv 01_RTL\DE2_115\BullpenVgaRenderer.sv 01_RTL\DE2_115\BullpenFpgaCore.sv 01_RTL\bullpen_masked_solver.v
```

The next step is to compile the design in Quartus II and test it on the DE2-115 board with VGA.
