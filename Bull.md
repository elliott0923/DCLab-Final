# Bullpen FPGA Runbook

這份文件說明目前 `MUS_GOGO_000000000006130613` 版本要開哪些終端機，以及每個終端機要貼哪些指令。

重點：

- 平常要讓 VGA 的 NEXT 從平板更新地圖，必須開 `next_map_bridge.py` 那個 Python terminal。
- Python bridge 會占用 `nios2-terminal`。bridge 開著時，不要另外開第二個 `nios2-terminal`。
- 每次 FPGA 板子重新開電後，需要重新燒 `.sof`，再下載 Nios `.elf`，最後開 NEXT bridge。
- 目前 NEXT 更新地圖採用「重新產生 header、重 build ELF、重新下載 ELF」的方式，會比單純送 BMAP 慢，但比較穩。

---

## 0. 專案路徑

所有指令都以這個資料夾為準：

```text
C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613
```

Nios II Command Shell 裡面的對應路徑是：

```bash
/cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613
```

---

## 1. Terminal A: Nios II Command Shell

用途：

- 燒錄 `.sof`
- 下載 `.elf`
- 必要時重新 compile Nios 軟體

請先打：

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613
```

設定工具路徑：

```bash
export PATH=/cygdrive/c/altera/15.0/nios2eds/bin:/cygdrive/c/altera/15.0/quartus/bin64:/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:/cygdrive/c/altera/15.0/nios2eds/sdk2/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/bin:/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/libexec/gcc/nios2-elf/4.9.1:$PATH
```

---

## 2. 每次 FPGA 重新開電後的完整流程

### 2.1 燒錄 SOF

在 Terminal A 貼：

```bash
quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA_time_limited.sof"
```

如果它看起來卡住很久，通常是 time-limited SOF / OpenCore Plus 視窗或程序沒有結束。這時可以先確認板子畫面是否已經重新啟動；若已經啟動，可以到 PowerShell 停掉 `quartus_pgm`。

PowerShell 停掉 `quartus_pgm`：

```powershell
Get-Process | Where-Object { $_.ProcessName -like '*quartus_pgm*' } | Stop-Process -Force
```

### 2.2 下載 Nios ELF

在 Terminal A 貼：

```bash
tr -d '\r' < /cygdrive/c/altera/15.0/nios2eds/bin/nios2-download > /tmp/nios2-download-lf.sh
chmod +x /tmp/nios2-download-lf.sh
/tmp/nios2-download-lf.sh -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf
```

成功時會看到類似：

```text
Downloaded ...
Verified OK
Starting processor at address ...
```

### 2.3 開 NEXT bridge

接著開 Terminal B。

---

## 3. Terminal B: PowerShell 或 CMD，專門跑 NEXT bridge

用途：

- 等待 VGA 上的 NEXT 按鈕事件
- 收到 NEXT 後，從平板擷取最新 map
- 產生 `bullpen_generated_map.h`
- 重 build Nios ELF
- 重新下載 ELF 到 FPGA

建議用 PowerShell 貼這行，會跳出一個新的 bridge 視窗：

```powershell
cmd.exe /c start "Bullpen NEXT bridge - MUS_GOGO" cmd.exe /k "set PYTHONDONTWRITEBYTECODE=1 && cd /d C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613 && python -u Bullpen\next_map_bridge.py"
```

這個新跳出的視窗不要關掉。

bridge 正常啟動後，會連到 JTAG UART，並等待板子送出 NEXT request。

按 VGA 上的 NEXT 之後，bridge 視窗應該會看到類似：

```text
[BULLPEN HOST] NEXT requested. Capture and send a fresh BMAP now.
[next-map] Capturing iPad map...
[nios-map] wrote DE2_115_NIOS_HOST_MOUSE_VGA\software\DE2_115_NIOS_HOST_MOUSE_VGA\bullpen_generated_map.h
[next-map] Rebuilding Nios ELF...
[DE2_115_NIOS_HOST_MOUSE_VGA build complete]
[next-map] Downloading refreshed ELF...
Verified OK
Starting processor at address ...
[BULLPEN HOST] Area: ...
```

看到 `Verified OK` 之後，Nios 會重新啟動，VGA 應該要載入新的平板地圖。

---

## 4. 不要另外開 nios2-terminal

NEXT bridge 本身會開 `nios2-terminal` 來聽 FPGA 的 JTAG UART。

所以 bridge 開著時，不要再另外執行：

```bash
nios2-terminal
```

如果開了第二個 terminal，可能會搶 JTAG UART，導致 NEXT 沒反應或訊息跑到錯的視窗。

---

## 5. 如果 NEXT 沒更新地圖，先檢查這幾件事

### 5.1 Bridge 視窗是不是還開著

按 NEXT 時，bridge 視窗應該要出現：

```text
[BULLPEN HOST] NEXT requested.
```

如果沒有，代表 FPGA 的訊息沒有被 bridge 接到。請重開 Terminal B 的 bridge。

### 5.2 有沒有其他 nios2-terminal 搶走 JTAG UART

PowerShell 檢查：

```powershell
Get-Process | Where-Object { $_.ProcessName -like '*nios2-terminal*' -or $_.ProcessName -like '*python*' -or $_.ProcessName -like '*bash*' }
```

如果要清掉舊的 bridge / terminal：

```powershell
Get-Process | Where-Object { $_.ProcessName -like '*nios2-terminal*' -or $_.ProcessName -like '*python*' -or $_.ProcessName -like '*bash*' } | Stop-Process -Force
```

然後重新開 Terminal B 的 bridge。

### 5.3 VGA 顯示模式

確認板子上：

```text
SW16 = 1
SW17 = 0
SW15 = 0
```

`SW16 = 1` 才是看 host / 平板匯入的 map。

### 5.4 Bridge 有抓到新 map，但 VGA 還是舊 map

這時看 bridge 視窗有沒有完整跑到：

```text
Verified OK
Starting processor at address ...
[BULLPEN HOST] Area: <新的 area map>
```

如果只有看到 `[nios-map] wrote ...`，但是沒有看到 `Verified OK`，代表新 map 只有寫進 header，還沒有成功下載新的 ELF 到 FPGA。

---

## 6. 只有改 C code 或 generated map 時，重 build Nios ELF

在 Terminal A：

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613/DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA
make clean
make DISABLE_STACKREPORT=1
```

下載 ELF：

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613
tr -d '\r' < /cygdrive/c/altera/15.0/nios2eds/bin/nios2-download > /tmp/nios2-download-lf.sh
chmod +x /tmp/nios2-download-lf.sh
/tmp/nios2-download-lf.sh -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf
```

---

## 7. 有改 Verilog / Qsys / top-level pin 時，重新 compile SOF

在 PowerShell：

```powershell
cd C:\Users\DCLAB\Desktop\MUS_GOGO_000000000006130613\DE2_115_NIOS_HOST_MOUSE_VGA
cmd.exe /c C:\altera\15.0\quartus\bin64\quartus_sh.exe --flow compile DE2_115_NIOS_HOST_MOUSE_VGA
```

compile 完後回到 Terminal A 燒錄 SOF：

```bash
cd /cygdrive/c/Users/DCLAB/Desktop/MUS_GOGO_000000000006130613
quartus_pgm.exe -m jtag -c 1 -o "p;DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA_time_limited.sof"
```

然後再下載 ELF：

```bash
tr -d '\r' < /cygdrive/c/altera/15.0/nios2eds/bin/nios2-download > /tmp/nios2-download-lf.sh
chmod +x /tmp/nios2-download-lf.sh
/tmp/nios2-download-lf.sh -g DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf
```

---

## 8. 最常用的最短流程

如果板子剛重新開電：

1. Terminal A: `cd` 到 MUS_GOGO。
2. Terminal A: 燒 `.sof`。
3. Terminal A: 下載 `.elf`。
4. Terminal B: 開 `next_map_bridge.py`。
5. VGA 上按 NEXT。
6. 等 bridge 視窗出現 `Verified OK`。
7. 確認 `SW16 = 1` 看新的平板 map。

如果板子沒有重新開電，只是要讓 NEXT 可以更新 map：

1. 確認 Terminal B 的 bridge 還開著。
2. 確認沒有其他 `nios2-terminal`。
3. VGA 上按 NEXT。
4. 等 bridge 視窗出現 `Verified OK`。

