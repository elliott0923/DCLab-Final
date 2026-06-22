# Bullpen Compile / Program / Run Commands

This project is currently located at:

```text
C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
```

Use **Windows PowerShell** unless a section explicitly says Nios II Command
Shell. The FPGA loses its `.sof` after board power-off, so after power cycling
the DE2-115 you must program the `.sof` again and then download the Nios ELF.

## 0. Board Switches

Normal play settings:

```text
SW16 = 1   // VGA uses the iPad / host-loaded map
SW17 = 0   // normal Bullpen VGA mode
SW15 = 0   // MUS hint off
```

Useful buttons:

```text
KEY0 = reset FPGA-side logic / USB mouse
KEY2 = toggle answer display
SW15 = turn MUS hint mode on/off
```

## 1. Go To Project Root

PowerShell:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
```

Nios II Command Shell equivalent:

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613
```

## 2. Compile FPGA Bitstream

Run this when RTL changed, for example after edits in `01_RTL` or
`DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.v`.

PowerShell:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613\DE2_115_NIOS_HOST_MOUSE_VGA
cmd.exe /c C:\altera\15.0\quartus\bin64\quartus_sh.exe --flow compile DE2_115_NIOS_HOST_MOUSE_VGA
```

Expected final result:

```text
Quartus II Full Compilation was successful. 0 errors
```

The generated SOF is:

```text
DE2_115_NIOS_HOST_MOUSE_VGA\DE2_115_NIOS_HOST_MOUSE_VGA_time_limited.sof
```

## 3. Program FPGA SOF

PowerShell from the project root:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
cmd.exe /c C:\altera\15.0\quartus\bin64\quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA\DE2_115_NIOS_HOST_MOUSE_VGA_time_limited.sof"
```

On this machine, `quartus_pgm` may keep running after the FPGA has already
been programmed because of the time-limited/OpenCore flow. If it appears stuck,
check the JTAG chain:

```powershell
& 'C:\altera\15.0\quartus\bin64\jtagconfig.exe'
```

Expected:

```text
1) USB-Blaster [USB-0]
  020F70DD   EP3C120/EP4CE115
```

If `quartus_pgm` is still stuck, close it:

```powershell
Get-Process | Where-Object { $_.ProcessName -like '*quartus_pgm*' -or $_.ProcessName -like '*cmd*' } | Select-Object Id,ProcessName,CPU,StartTime
Stop-Process -Id <quartus_pgm_pid>,<cmd_pid>
```

Then continue with the ELF download.

## 4. Build Nios ELF

Run this when C code or generated map headers changed.

PowerShell:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613\DE2_115_NIOS_HOST_MOUSE_VGA\software\DE2_115_NIOS_HOST_MOUSE_VGA
& 'C:\altera\15.0\quartus\bin64\cygwin\bin\bash.exe' --noprofile --norc -lc 'export PATH=/cygdrive/c/altera/15.0/nios2eds/bin:/cygdrive/c/altera/15.0/quartus/bin64:/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:/cygdrive/c/altera/15.0/nios2eds/sdk2/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/libexec/gcc/nios2-elf/4.9.1:$PATH; make DISABLE_STACKREPORT=1'
```

Expected:

```text
[DE2_115_NIOS_HOST_MOUSE_VGA build complete]
```

## 5. Download Nios ELF

PowerShell from the project root:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
$src = 'C:\altera\15.0\nios2eds\bin\nios2-download'
$dst = Join-Path (Get-Location) 'nios2-download-lf.sh'
$text = [System.IO.File]::ReadAllText($src)
$text = $text -replace "`r`n", "`n"
[System.IO.File]::WriteAllText($dst, $text, [System.Text.Encoding]::ASCII)
& 'C:\altera\15.0\quartus\bin64\cygwin\bin\bash.exe' --noprofile --norc -lc 'export PATH=/cygdrive/c/altera/15.0/nios2eds/bin:/cygdrive/c/altera/15.0/quartus/bin64:/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:/cygdrive/c/altera/15.0/nios2eds/sdk2/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/libexec/gcc/nios2-elf/4.9.1:$PATH; cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613; chmod +x ./nios2-download-lf.sh; ./nios2-download-lf.sh -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf'
Remove-Item -LiteralPath $dst -Force
```

Expected:

```text
Verified OK
Starting processor at address 0x000001BC
```

## 6. Check Board Terminal

PowerShell:

```powershell
& 'C:\altera\15.0\quartus\bin64\nios2-terminal.exe' --flush --quit-after=10
```

Expected startup messages:

```text
[BULLPEN HOST] Auto-submitting generated 10x10 map now.
[BULLPEN HOST] Loaded 10x10 map. Press KEY2 to start solver.
[INFO]:Mouse Detected!!!
[MOUSE XY]:...
```

If the USB mouse does not move after programming, press `KEY0` once.

## 7. Start NEXT Map Bridge

Keep this terminal open while using the board. It listens for the VGA NEXT
button and rebuilds/downloads the new generated map.

PowerShell from the project root:

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
cmd.exe /c start "Bullpen NEXT bridge" cmd.exe /k python -u Bullpen\next_map_bridge.py
```

When NEXT is pressed, the Python terminal should print the new MAP capture /
generation / download status. It sends the live map with `BMAP`. The bridge no
longer computes or sends an optimized motor route.

## 8. One-Shot Full Run After Power Cycle

Use this when the board was powered off and the latest `.sof` / `.elf` already
exist.

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
cmd.exe /c C:\altera\15.0\quartus\bin64\quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA\DE2_115_NIOS_HOST_MOUSE_VGA_time_limited.sof"
```

If the programmer hangs, stop the stuck `quartus_pgm` process as described in
section 3, then run:

```powershell
$src = 'C:\altera\15.0\nios2eds\bin\nios2-download'
$dst = Join-Path (Get-Location) 'nios2-download-lf.sh'
$text = [System.IO.File]::ReadAllText($src)
$text = $text -replace "`r`n", "`n"
[System.IO.File]::WriteAllText($dst, $text, [System.Text.Encoding]::ASCII)
& 'C:\altera\15.0\quartus\bin64\cygwin\bin\bash.exe' --noprofile --norc -lc 'export PATH=/cygdrive/c/altera/15.0/nios2eds/bin:/cygdrive/c/altera/15.0/quartus/bin64:/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:/cygdrive/c/altera/15.0/nios2eds/sdk2/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/libexec/gcc/nios2-elf/4.9.1:$PATH; cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613; chmod +x ./nios2-download-lf.sh; ./nios2-download-lf.sh -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf'
Remove-Item -LiteralPath $dst -Force
cmd.exe /c start "Bullpen NEXT bridge" cmd.exe /k python -u Bullpen\next_map_bridge.py
```

## 9. DRV8825 / NEMA17 GPIO Wiring

The stepper motor drivers are independent from the Bullpen VGA/map/solver logic.
They are generated with `StepperDrv8825` and connected only to GPIO pins.

Motor 0 DRV8825 signals:

```text
DE2 GPIO[0] PIN_AB22 -> STEP
DE2 GPIO[1] PIN_AC15 -> DIR
DE2 GPIO[2] PIN_AB21 -> ENABLE_N   // low active, currently 0
DE2 GPIO[3] PIN_Y17  -> SLEEP_N    // currently 1
DE2 GPIO[4] PIN_AC21 -> RESET_N    // currently 1
DE2 GPIO[5] PIN_Y16  -> MS1
DE2 GPIO[6] PIN_AD21 -> MS2
DE2 GPIO[7] PIN_AE16 -> MS3
DE2 GPIO[32] PIN_AF20 -> LIMIT_STOP input, active high
```

Motor 1 DRV8825 signals:

```text
DE2 GPIO[16] PIN_AF25 -> STEP
DE2 GPIO[9]  PIN_AE15 -> DIR
DE2 GPIO[10] PIN_AC19 -> ENABLE_N   // low active, currently 0
DE2 GPIO[11] PIN_AF16 -> SLEEP_N    // currently 1
DE2 GPIO[12] PIN_AD19 -> RESET_N    // currently 1
DE2 GPIO[13] PIN_AF15 -> MS1
DE2 GPIO[14] PIN_AF24 -> MS2
DE2 GPIO[15] PIN_AE21 -> MS3
DE2 GPIO[33] PIN_AH26 -> LIMIT_STOP input, active high
```

Current motor settings for both motors:

```text
STEP frequency = 10 kHz square wave
DIR = 1
MS1/MS2/MS3 = 1/0/1 = DRV8825 1/32 microstep mode
After reset, both stepper motors are idle.
Press KEY1 to enter homing/calibration mode.
During homing, both motors run in the current DIR direction.
GPIO[32] = 1 latches Motor 0 as homed and stops Motor 0 STEP pulses.
GPIO[33] = 1 latches Motor 1 as homed and stops Motor 1 STEP pulses.
When both motors are homed, homing mode ends and GPIO[32]/GPIO[33] are ignored until reset or the next KEY1 press.
Press KEY3 after homing to run a reverse measurement jog:
SW13 = 0: Motor 0 reverses for 0.51 seconds, Motor 1 reverses for 1.0 seconds, then both motors stop.
This measured motion moves the pen from VGA grid (1,1) to about (5,3).
Motor 1 controls X: 1.0 seconds moves 4 cells, so X is about 0.25 s/grid.
Motor 0 controls Y: 0.51 seconds moves 2 cells, so Y is about 0.255 s/grid.
SW13 = 1: KEY3 runs a square-corner route after homing: (1,1) -> (1,10) -> (10,10) -> (10,1) -> (1,1).
Each X 9-cell side moves for 2.25 seconds; each Y 9-cell side moves for 2.295 seconds.
The square route dwells 0.5 seconds at each reached vertex.
SW12 = 1: KEY3 walks the current VGA map solution. The FPGA solves the currently
displayed map if needed, then scans the 100-bit solution board in an S pattern
from the lower-left row upward. It visits each solution cell and returns to
(1,1) after all solution cells are tapped.
Motor 1 controls X at 0.25 seconds/grid and Motor 0 controls Y at
0.255 seconds/grid. At every solution point, the servo automatically performs
one SW14-style tap: 0.5 seconds at the SW14=1 position, then 0.5 seconds back
at the SW14=0 position. After all solution points are tapped, the pen returns
to (1,1).
SW12 has priority over SW13 when both switches are on.
During KEY3 motion, GPIO[32]/GPIO[33] are ignored because the pen carriage is expected to move away from the homing switches.
```

Electrical notes:

```text
FPGA GPIO is 3.3 V logic.
FPGA GND and DRV8825 GND must be connected together.
The GPIO[32] and GPIO[33] limit switch signals must not exceed 3.3 V.
Use pull-downs or otherwise drive GPIO[32]/GPIO[33] low when switches are open.
Do not power the motor from the FPGA board.
Set the DRV8825 current limit before connecting/running each NEMA17 motor.
```

## 10. MG996R Servo Wiring

The MG996R servo output is independent from the Bullpen VGA/map/solver logic.
It is controlled by `SW14`.

```text
DE2 GPIO[17] PIN_AC22 -> MG996R signal/PWM
```

Current servo PWM:

```text
PWM period = 20 ms / 50 Hz
Pulse A = 1.0 ms
Pulse B = 1.25 ms
SW14 = 0 -> Pulse A
SW14 = 1 -> Pulse B
LEDR14 = SW14, servo target-position indicator
During SW12 solution walking, the automatic tap overrides SW14 and LEDR14
shows the active servo target.
Ramp step = 50 us per 20 ms PWM frame
Approximate motion = smaller than the previous 90-degree travel, reached in about 0.1 seconds
```

Electrical notes:

```text
Power the MG996R from an external 5 V to 6 V supply with enough current.
Do not power the MG996R from the FPGA board.
Connect external servo power GND and DE2-115 GND together.
The FPGA signal is 3.3 V logic; MG996R usually accepts this as a control input.
```

## 11. Bullpen Controls

Mouse:

```text
Left click  = place/remove bull
Right click = place/remove small X mark only; does not affect solver logic
NEXT button = capture/import a fresh map through the Python bridge
```

Solver:

```text
KEY2 once  = show answer
KEY2 again = return to blank player-answer mode
```

MUS hint:

```text
SW15 ON  = start/show MUS hint for current player board
SW15 OFF = immediately cancel/clear MUS and return to play mode
```

MUS lamp layout:

```text
Left column   = Row 0..9
Middle column = Column 0..9
Right column  = Area 0..9, colored by the map area color
Bottom middle = adjacency rule
```
