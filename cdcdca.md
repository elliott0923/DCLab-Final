------------------------------------------------
Altera Nios2 Command Shell [GCC 4]

Version 15.0, Build 145
------------------------------------------------

DCLAB@DCLAB-GROUP3 /cygdrive/c/altera/15.0
$ cd /d C:\Users\DCLAB\Desktop\Final_Project_BULLPEN_Success_MUS\DE2_115_NIOS_HOST_MOUSE_VG
A\demo_batch
bash: cd: /d: No such file or directory

DCLAB@DCLAB-GROUP3 /cygdrive/c/altera/15.0
$ nios_host_mouse_vga.bat

DCLAB@DCLAB-GROUP3 /cygdrive/c/altera/15.0
$ cd /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MO
USE_VGA/demo_batch

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ ls
DE2_115_NIOS_HOST_MOUSE_VGA.elf  nios_host_mouse_vga.bat
DE2_115_NIOS_HOST_MOUSE_VGA.sof  test_bashrc

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ ./nios_host_mouse_vga.bat
系統找不到指定的路徑。
系統找不到指定的路徑。

C:\Users\DCLAB\Desktop\Final_Project_BULLPEN_Success_MUS\DE2_115_NIOS_HOST_MOUSE_VGA\demo_batch>pause
請按任意鍵繼續 . . .

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ /cygdrive/c/altera/15.0/quartus/bin/quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_
MOUSE_VGA.sof"
bash: /cygdrive/c/altera/15.0/quartus/bin/quartus_pgm.exe: No such file or directory

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ find /cygdrive/c/altera/15.0 -name quartus_pgm.exe
/cygdrive/c/altera/15.0/quartus/bin64/quartus_pgm.exe

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ echo $QUARTUS_ROOTDIR
C:/altera/15.0/quartus

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ echo $SOPC_KIT_NIOS2
C:/altera/15.0/nios2eds

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ which quartus_pgm
/cygdrive/c/altera/15.0/quartus/bin64/quartus_pgm

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ which nios2-download
/cygdrive/c/altera/15.0/nios2eds/bin/nios2-download

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ quartus_pgm -l
Info: *******************************************************************
Info: Running Quartus II 64-Bit Programmer
    Info: Version 15.0.0 Build 145 04/22/2015 SJ Full Version
    Info: Copyright (C) 1991-2015 Altera Corporation. All rights reserved.
    Info: Your use of Altera Corporation's design tools, logic functions
    Info: and other software and tools, and its AMPP partner logic
    Info: functions, and any output files from any of the foregoing
    Info: (including device programming or simulation files), and any
    Info: associated documentation or information are expressly subject
    Info: to the terms and conditions of the Altera Program License
    Info: Subscription Agreement, the Altera Quartus II License Agreement,
    Info: the Altera MegaCore Function License Agreement, or other
    Info: applicable license agreement, including, without limitation,
    Info: that your use is for the sole purpose of programming logic
    Info: devices manufactured by Altera and sold by Altera or its
    Info: authorized distributors.  Please refer to the applicable
    Info: agreement for further details.
    Info: Processing started: Wed Jun 10 20:53:42 2026
Info: Command: quartus_pgm -l
1) USB-Blaster [USB-0]
Info: Quartus II 64-Bit Programmer was successful. 0 errors, 0 warnings
    Info: Peak virtual memory: 4373 megabytes
    Info: Processing ended: Wed Jun 10 20:53:46 2026
    Info: Elapsed time: 00:00:04
    Info: Total CPU time (on all processors): 00:00:00

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ quartus_pgm -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA.sof"
Info: *******************************************************************
Info: Running Quartus II 64-Bit Programmer
    Info: Version 15.0.0 Build 145 04/22/2015 SJ Full Version
    Info: Copyright (C) 1991-2015 Altera Corporation. All rights reserved.
    Info: Your use of Altera Corporation's design tools, logic functions
    Info: and other software and tools, and its AMPP partner logic
    Info: functions, and any output files from any of the foregoing
    Info: (including device programming or simulation files), and any
    Info: associated documentation or information are expressly subject
    Info: to the terms and conditions of the Altera Program License
    Info: Subscription Agreement, the Altera Quartus II License Agreement,
    Info: the Altera MegaCore Function License Agreement, or other
    Info: applicable license agreement, including, without limitation,
    Info: that your use is for the sole purpose of programming logic
    Info: devices manufactured by Altera and sold by Altera or its
    Info: authorized distributors.  Please refer to the applicable
    Info: agreement for further details.
    Info: Processing started: Wed Jun 10 20:54:03 2026
Info: Command: quartus_pgm -m jtag -c 1 -o p;DE2_115_NIOS_HOST_MOUSE_VGA.sof
Info (213045): Using programming cable "USB-Blaster [USB-0]"
Info (213011): Using programming file DE2_115_NIOS_HOST_MOUSE_VGA.sof with checksum 0x02E7AC0C for device EP4CE115F29@1
Info (209060): Started Programmer operation at Wed Jun 10 20:54:08 2026
Info (209016): Configuring device index 1
Info (209017): Device 1 contains JTAG ID code 0x020F70DD
Info (209007): Configuration succeeded -- 1 device(s) configured
Info (209011): Successfully performed operation(s)
Info (209061): Ended Programmer operation at Wed Jun 10 20:54:14 2026
Info: Quartus II 64-Bit Programmer was successful. 0 errors, 0 warnings
    Info: Peak virtual memory: 4399 megabytes
    Info: Processing ended: Wed Jun 10 20:54:14 2026
    Info: Elapsed time: 00:00:11
    Info: Total CPU time (on all processors): 00:00:01

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ nios2-download DE2_115_NIOS_HOST_MOUSE_VGA.elf -c "USB-Blaster [USB-0]" -r -g
Using cable "USB-Blaster [USB-0]", device 1, instance 0x00
Resetting and pausing target processor: OK
Initializing CPU cache (if present)
OK
Downloaded 80KB in 1.0s (80.0KB/s)
Verified OK
Starting processor at address 0x000001B4

DCLAB@DCLAB-GROUP3 /cygdrive/c/Users/DCLAB/Desktop/Final_Project_BULLPEN_Success_MUS/DE2_115_NIOS_HOST_MOUSE_VGA/demo_batch
$ nios2-terminal -c "USB-Blaster [USB-0]"


taskkill /F /PID 6024
當跑道有一個怪怪的error的時候就是被占掉了