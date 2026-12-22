# CSUN ECE 520/L - Design Project Part 2: SPI Sensor SoC Integration

## Overview
In this assignment, I integrated the verified SPI Master module from Design Project Part 1 into a custom AXI4-Lite peripheral IP (`spi_controller_v1_0`), packaged it in Vivado, and connected it to the Zynq Processing System (PS) on the Zybo Z7-10 board via an AXI interconnect. The SPI signals (`cs_n`, `sclk`, `mosi`, `miso`) were routed externally to PMOD JA to interface with a Digilent PMOD ALS ambient light sensor (Texas Instruments ADC081S021 8-bit ADC). Finally, I exported the hardware platform to Vitis IDE and developed a C application (`helloworld.c`) that configures the IP over memory-mapped registers and provides an interactive serial terminal menu for reading and analyzing ambient light data.

---

## Design Summary

The system uses a hardware/software co-design architecture centered around a custom AXI4-Lite slave peripheral mapped at base address `0x43C0_0000` (64K range) operating with a 50 MHz `FCLK_CLK0` sourced from the Zynq PS.

* **Top-Level IP Wrapper (`spi_controller_v1_0.vhd`)**: Exposes the standard 32-bit data / 5-bit address AXI4-Lite slave interface (`S00_AXI`) along with the four external SPI ports (`sclk`, `cs_n`, `mosi`, `miso`), passing all signals directly to the `spi_controller_v1_0_S00_AXI` instance.
* **AXI Register Block (`spi_controller_v1_0_S00_AXI.vhd`)**: Implements the memory-mapped register file and instantiates `spi_master`. It manages:
  * **Self-Clearing Pulses**: Writing `'1'` to `SW_RST_REG[0]` (`0x04`) or `SPI_CTRL_REG[0]` (`0x08`) generates a single-cycle `sw_rst` or `start` pulse that automatically clears on the following `S_AXI_ACLK` edge.
  * **Software Reset Gating**: Combines the AXI reset and software reset via `spi_rst_n <= S_AXI_ARESETN and (not sw_rst)`, resetting `spi_master`, `done_latched`, and `rx_data_latched` while preserving configuration registers (`spi_en`, `clk_div`, `tx_data`).
  * **Done & RX Latching**: Captures `done` into `done_latched` (cleared on reads of `SPI_STATUS_REG` at `0x0C`, with simultaneous `done` taking priority) and latches `rx_data_wire` into `rx_data_latched` one cycle after `done` (`done_d1 = '1'`).
  * **Read-Only & Reserved Protection**: Forces `FPGA_REV_REG` (`0x00`) to `0x5200_AAAA`, ignores writes to read-only registers, and masks all reserved bits to zero on readback.

### Register Map (`BASE = 0x43C0_0000`)

| Offset | Register Name | Access | Reset Value | Description |
| :--- | :--- | :--- | :--- | :--- |
| `0x00` | `FPGA_REV_REG` | RO | `0x5200_AAAA` | Fixed FPGA revision ID for AXI bus verification |
| `0x04` | `SW_RST_REG` | WO | `0x0000_0000` | Bit `[0]`: self-clearing software reset pulse (reads `0`) |
| `0x08` | `SPI_CTRL_REG` | RW/WO | `0x0000_0000` | Bit `[1]`: `SPI_EN` (RW); Bit `[0]`: self-clearing `START` (WO) |
| `0x0C` | `SPI_STATUS_REG` | RO | `0x0000_0000` | Bit `[1]`: `DONE` (clear-on-read); Bit `[0]`: `BUSY` |
| `0x10` | `SPI_TX_REG` | RW | `0x0000_0000` | Bits `[15:0]`: 16-bit transmit data |
| `0x14` | `SPI_RX_REG` | RO | `0x0000_0000` | Bits `[15:0]`: latched 16-bit receive data |
| `0x18` | `SPI_CLK_DIV_REG` | RW | `0x0000_0000` | Bits `[7:0]`: clock divider (`0x06`–`0x18` for 1–4 MHz SCLK) |

* **Hardware Constraints (PMOD JA)**: Routed `cs_n` (`N15`, JA1), `mosi` (`L14`, JA2), `miso` (`K16`, JA3), and `sclk` (`K14`, JA4) using `LVCMOS33`.
* **Embedded Software (`helloworld.c`)**: Initializes the IP by asserting `SW_RST` and setting `SPI_CLK_DIV_REG = 0x0C`, then enters an interactive `while(1)` UART menu loop (115200 baud) supporting:
  * `[1]` Single SPI read (writes `0x0000` to TX, pulses `START` with current `SPI_EN`, polls `DONE` with timeout)
  * `[2]` Enable SPI controller (`SPI_EN = 1`) / `[3]` Disable SPI controller (`SPI_EN = 0`)
  * `[4]` Dump all registers by name/offset and display the extracted 8-bit light level
  * `[5]` Set `CLK_DIV` in hex (enforces `0x06`–`0x18` range), read back, and print resulting SCLK frequency
  * `[6]` Perform 16 consecutive reads (~100 ms apart) and report min, average, and max 8-bit values
  * `[h]` Display menu / `[r]` Assert software reset (`SW_RST = 1`)

---

## Verification and Results

### Simulation (`tb_spi_controller_v1_0.vhd`)
The packaged IP was verified using a self-checking VHDL AXI4-Lite testbench (`tb_spi_controller_v1_0`) built on `testing_pkg` with a simple SPI loopback (`miso <= mosi when cs_n = '0' else '0'`):

* **Test 1 (Revision & Reset Defaults)**: Verified `FPGA_REV_REG = 0x5200_AAAA`, `SPI_STATUS_REG = 0x0000_0000`, and `SPI_RX_REG = 0x0000_0000` after active-low reset.
* **Test 2 (Self-Clearing Reset)**: Wrote `0x0000_0001` to `SW_RST_REG` and confirmed it reads back as `0x0000_0000`.
* **Test 3 (Read-Only Protection)**: Wrote `0xDEAD_BEEF` to `FPGA_REV_REG` and confirmed it still reads back as `0x5200_AAAA`.
* **Test 4 (SPI Transfer & Status Clear)**: Set `CLK_DIV = 0x04`, `TX_DATA = 0xA55A`, and wrote `0x03` to `SPI_CTRL_REG`; confirmed `START` self-cleared (`SPI_CTRL_REG = 0x02`), polled `DONE = 1`, verified `DONE` cleared on subsequent read (`0x00`), and verified `SPI_RX_REG = 0xA55A`.
* **Test 5 (Second Transfer)**: Repeated transfer with `TX_DATA = 0x1234` and verified `SPI_RX_REG = 0x1234`.

### Hardware & Software Verification
The bitstream and `.xsa` hardware platform were exported to Vitis IDE, programmed onto the Zybo Z7-10 with the PMOD ALS attached to PMOD JA, and exercised via all interactive serial terminal menu commands (`1`–`6`, `h`, `r`).

---

## References

1. Digilent Inc., *Zybo Z7 Product Page* and *Zybo Z7 Reference Manual*.
3. Digilent Inc., *PMOD ALS Reference Manual*.
4. Texas Instruments, *ADC081S021 8-Bit, 50-kSPS to 200-kSPS ADC Datasheet*.
5. Vishay Semiconductor, *TEMT6000X01 Ambient Light Sensor*.
6. AMD/Xilinx, *Creating and Packaging Custom IP User Guide*.
7. Analog Devices, *Introduction to SPI Interface*.