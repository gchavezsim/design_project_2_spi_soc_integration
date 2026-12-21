/******************************************************************************
* Copyright (C) 2023 Advanced Micro Devices, Inc. All Rights Reserved.
* SPDX-License-Identifier: MIT
******************************************************************************/
/*
 * helloworld.c: simple test application
 *
 * This application configures UART 16550 to baud rate 9600.
 * PS7 UART (Zynq) is not initialized by this application, since
 * bootrom/bsp configures it to baud rate 115200
 *
 * ------------------------------------------------
 * | UART TYPE   BAUD RATE                        |
 * ------------------------------------------------
 *   uartns550   9600
 *   uartlite    Configurable only in HW design
 *   ps7_uart    115200 (configured by bootrom/bsp)
 */

#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "sleep.h"

/* Required Register Definitions*/
#define SPI_CTRL_BASE     0x43C00000U
#define FPGA_REV_REG      0x00U
#define SW_RST_REG        0x04U
#define SPI_CTRL_REG      0x08U
#define SPI_STATUS_REG    0x0CU
#define SPI_TX_REG        0x10U
#define SPI_RX_REG        0x14U
#define SPI_CLK_DIV_REG   0x18U

/* Bit Masks */
#define CTRL_START_MASK   (1U << 0)
#define CTRL_SPI_EN_MASK  (1U << 1)
#define STATUS_BUSY_MASK  (1U << 0)
#define STATUS_DONE_MASK  (1U << 1)

/* Clock & ADC081S021 Constants */
#define AXI_CLK_HZ        50000000.0
#define CLK_DIV_MIN       0x06U
#define CLK_DIV_MAX       0x18U
#define BUSY_TIMEOUT_POLLS 500000U
#define SAMPLE_COUNT      16U

static uint8_t g_spi_en = 0U;

extern char inbyte(void);

static inline void reg_write(uint32_t offset, uint32_t value) {
    Xil_Out32(SPI_CTRL_BASE + offset, value);
}

static inline uint32_t reg_read(uint32_t offset) {
    return Xil_In32(SPI_CTRL_BASE + offset);
}

/* Extracts the 8-bit light reading from the 16-bit SPI RX word.
 * For ADC081S021 16-bit transfers (3 leading zeros, 8 data bits [11:4], 5 trailing bits),
 */
static uint8_t extract_light_8bit(uint16_t rx_word) {
    return (uint8_t)((rx_word >> 4) & 0xFFU);
}


/* Performs one SPI transfer using current SPI_EN state; returns 0 on OK, -1 on timeout */
static int spi_single_read(uint16_t *rx_out) {
    uint32_t polls = 0U;
    uint32_t status = 0U;
    uint32_t ctrl_cmd = (g_spi_en ? CTRL_SPI_EN_MASK : 0U) | CTRL_START_MASK;

    if (g_spi_en == 0U) {
        return -1;
    }

    /* Clear any stale DONE flag before starting */
    (void)reg_read(SPI_STATUS_REG);

    reg_write(SPI_TX_REG, 0x0000U);
    reg_write(SPI_CTRL_REG, ctrl_cmd);

    /* Poll SPI_STATUS_REG until DONE (bit 1) is set */
    do {
        status = reg_read(SPI_STATUS_REG);
        polls++;
        if (polls >= BUSY_TIMEOUT_POLLS) {
            return -1;
        }
    } while ((status & STATUS_DONE_MASK) == 0U);

    if (rx_out != NULL) {
        *rx_out = (uint16_t)(reg_read(SPI_RX_REG) & 0xFFFFU);
    }

    return 0;
}

// Press '1':
static void cmd_single_read(void) {
    uint16_t rx_val = 0U;
    xil_printf("\r\n[CMD 1] Single SPI Read (SPI_EN=%u)...\r\n", (unsigned int)g_spi_en);

    if (spi_single_read(&rx_val) != 0) {
        xil_printf("  TIMEOUT: BUSY did not complete (check SPI_EN=1 and SCLK/loopback/sensor).\r\n");
        return;
    }

    xil_printf("  Transfer complete. SPI_RX_REG = 0x%04X | 8-bit Light = %u (0x%02X)\r\n",
               (unsigned int)rx_val,
               (unsigned int)extract_light_8bit(rx_val),
               (unsigned int)extract_light_8bit(rx_val));
}

// Press '2':
static void cmd_enable_spi(void) {
    g_spi_en = 1U;
    reg_write(SPI_CTRL_REG, CTRL_SPI_EN_MASK);
    xil_printf("\r\n[CMD 2] SPI controller ENABLED (SPI_EN = 1, SPI_CTRL_REG = 0x%08lX)\r\n",
               (unsigned long)reg_read(SPI_CTRL_REG));
}

// Press '3':
static void cmd_disable_spi(void) {
    g_spi_en = 0U;
    reg_write(SPI_CTRL_REG, 0x00000000U);
    xil_printf("\r\n[CMD 3] SPI controller DISABLED (SPI_EN = 0, SPI_CTRL_REG = 0x%08lX)\r\n",
               (unsigned long)reg_read(SPI_CTRL_REG));
}

// Press '4':
static void cmd_dump_registers(void) {
    uint32_t rev     = reg_read(FPGA_REV_REG);
    uint32_t sw_rst  = reg_read(SW_RST_REG);
    uint32_t ctrl    = reg_read(SPI_CTRL_REG);
    uint32_t status  = reg_read(SPI_STATUS_REG);
    uint32_t tx_reg  = reg_read(SPI_TX_REG);
    uint32_t rx_reg  = reg_read(SPI_RX_REG);
    uint32_t clk_div = reg_read(SPI_CLK_DIV_REG);

    uint8_t light_8b = extract_light_8bit((uint16_t)(rx_reg & 0xFFFFU));

    xil_printf("\r\n[CMD 4] Register Dump & Current Light Level:\r\n");
    xil_printf("  FPGA_REV_REG    (0x00) : 0x%08lX\r\n", (unsigned long)rev);
    xil_printf("  SW_RST_REG      (0x04) : 0x%08lX\r\n", (unsigned long)sw_rst);
    xil_printf("  SPI_CTRL_REG    (0x08) : 0x%08lX (SPI_EN=%lu)\r\n",
               (unsigned long)ctrl, (unsigned long)((ctrl >> 1) & 1U));
    xil_printf("  SPI_STATUS_REG  (0x0C) : 0x%08lX (BUSY=%lu, DONE=%lu)\r\n",
               (unsigned long)status,
               (unsigned long)(status & 1U),
               (unsigned long)((status >> 1) & 1U));
    xil_printf("  SPI_TX_REG      (0x10) : 0x%08lX\r\n", (unsigned long)tx_reg);
    xil_printf("  SPI_RX_REG      (0x14) : 0x%08lX\r\n", (unsigned long)rx_reg);
    xil_printf("  SPI_CLK_DIV_REG (0x18) : 0x%08lX\r\n", (unsigned long)clk_div);
    xil_printf("  Current 8-bit Light Level : %u (0x%02X)\r\n",
               (unsigned int)light_8b, (unsigned int)light_8b);
}

// Press '4':
static void read_hex_line(char *buf, size_t max_len) {
    size_t idx = 0U;
    while (idx < (max_len - 1U)) {
        char ch = inbyte();
        if (ch == '\r' || ch == '\n') {
            xil_printf("\r\n");
            break;
        } else if ((ch == '\b' || ch == 0x7FU) && idx > 0U) {
            idx--;
            xil_printf("\b \b");
        } else if (ch >= 0x20 && ch <= 0x7E) {
            buf[idx++] = ch;
            xil_printf("%c", ch);
        }
    }
    buf[idx] = '\0';
}


// Press '5':
static void cmd_set_clk_div(void) {
    char line[16];
    char *endptr = NULL;
    unsigned long val = 0UL;
    uint32_t rb = 0U;
    double sclk_hz = 0.0;
    double sclk_mhz = 0.0;

    xil_printf("\r\n[CMD 5] Enter new CLK_DIV in hex (valid range 0x06 to 0x18): 0x");
    read_hex_line(line, sizeof(line));

    if (line[0] == '\0') {
        xil_printf("  REJECTED: Empty input. Valid range is 0x06 to 0x18.\r\n");
        return;
    }

    val = strtoul(line, &endptr, 16);
    if (*endptr != '\0' || val < CLK_DIV_MIN || val > CLK_DIV_MAX) {
        xil_printf("  REJECTED: 0x%s is outside valid range 0x06 to 0x18.\r\n", line);
        return;
    }

    reg_write(SPI_CLK_DIV_REG, (uint32_t)(val & 0xFFU));
    rb = reg_read(SPI_CLK_DIV_REG) & 0xFFU;

    sclk_hz  = AXI_CLK_HZ / (2.0 * (double)rb);
    sclk_mhz = sclk_hz / 1.0e6;

    xil_printf("  Confirmed SPI_CLK_DIV_REG = 0x%02lX (%lu) | Resulting SCLK = %d.%03d MHz\r\n",
               (unsigned long)rb,
               (unsigned long)rb,
               (int)sclk_mhz,
               (int)((sclk_mhz - (int)sclk_mhz) * 1000.0 + 0.5));
}

// Press '6':
static void cmd_multi_read_stats(void) {
    uint8_t min_val = 255U;
    uint8_t max_val = 0U;
    uint32_t sum_val = 0U;
    uint32_t valid_count = 0U;

    xil_printf("\r\n[CMD 6] Capturing %u consecutive SPI reads (~100 ms apart)...\r\n",
               (unsigned int)SAMPLE_COUNT);

    for (uint32_t i = 0U; i < SAMPLE_COUNT; i++) {
        uint16_t rx_raw = 0U;
        if (spi_single_read(&rx_raw) == 0) {
            uint8_t sample = extract_light_8bit(rx_raw);
            if (sample < min_val) min_val = sample;
            if (sample > max_val) max_val = sample;
            sum_val += (uint32_t)sample;
            valid_count++;
            xil_printf("  Sample %2lu: 8-bit=%3u (0x%02X, raw=0x%04X)\r\n",
                       (unsigned long)(i + 1U),
                       (unsigned int)sample,
                       (unsigned int)sample,
                       (unsigned int)rx_raw);
        } else {
            xil_printf("  Sample %2lu: TIMEOUT (check SPI_EN=1)\r\n", (unsigned long)(i + 1U));
        }

        if (i < (SAMPLE_COUNT - 1U)) {
            usleep(100000U); /* ~100 ms */
        }
    }

    if (valid_count == 0U) {
        xil_printf("  No valid samples captured.\r\n");
        return;
    }

    {
        uint32_t avg_whole = sum_val / valid_count;
        uint32_t avg_tenths = ((sum_val % valid_count) * 10U + (valid_count / 2U)) / valid_count;
        xil_printf("  Summary (%lu/%lu valid): MIN = %u (0x%02X) | AVG = %lu.%lu | MAX = %u (0x%02X)\r\n",
                   (unsigned long)valid_count,
                   (unsigned long)SAMPLE_COUNT,
                   (unsigned int)min_val, (unsigned int)min_val,
                   (unsigned long)avg_whole, (unsigned long)avg_tenths,
                   (unsigned int)max_val, (unsigned int)max_val);
    }
}

// Press 'H' or 'h'
static void print_menu(void) {
    xil_printf("\r\n============================================================\r\n");
    xil_printf("  ECE 520/L SPI Sensor SoC Controller Menu\r\n");
    xil_printf("  Gerardo Chavez-Simon\r\n");
    xil_printf("============================================================\r\n");
    xil_printf("  [1] Single SPI read (TX=0x0000, set START, poll BUSY, read RX)\r\n");
    xil_printf("  [2] Enable SPI controller (SPI_EN = 1)\r\n");
    xil_printf("  [3] Disable SPI controller (SPI_EN = 0)\r\n");
    xil_printf("  [4] Print all registers + current 8-bit light level\r\n");
    xil_printf("  [5] Set CLK_DIV in hex (0x06 .. 0x18) + readback & SCLK freq\r\n");
    xil_printf("  [6] 16 consecutive SPI reads (~100 ms apart) -> min/avg/max\r\n");
    xil_printf("  [h] Display this menu and command descriptions\r\n");
    xil_printf("  [r] Software reset (set SW_RST bit in SW_RST_REG)\r\n");
    xil_printf("============================================================\r\n");
    xil_printf("Enter command: ");
}

// Press 'R' or 'r':
static void cmd_soft_reset(void) {
    reg_write(SW_RST_REG, 0x00000001U);
    g_spi_en = 0U;
    xil_printf("\r\n[CMD r] Software reset asserted (SW_RST = 1); SPI_EN shadow cleared to 0.\r\n");
}

int main(void) {
    char cmd;

    /* Initial safe state before entering interactive loop */
    reg_write(SW_RST_REG, 0x00000001U);
    reg_write(SPI_CLK_DIV_REG, 0x0CU); /* 0x0C is inside 0x06..0x18 */
    g_spi_en = 0U;

    print_menu();

    while (1) {
        cmd = inbyte();

        switch (cmd) {
            case '1':
                cmd_single_read();
                break;
            case '2':
                cmd_enable_spi();
                break;
            case '3':
                cmd_disable_spi();
                break;
            case '4':
                cmd_dump_registers();
                break;
            case '5':
                cmd_set_clk_div();
                break;
            case '6':
                cmd_multi_read_stats();
                break;
            case 'h':
            case 'H':
                print_menu();
                break;
            case 'r':
            case 'R':
                cmd_soft_reset();
                break;
            case '\r':
            case '\n':
                /* Ignore bare newlines */
                break;
            default:
                xil_printf("\r\nUnknown key '%c'. Press 'h' for menu.\r\n", cmd);
                break;
        }
    }

    return 0;
}