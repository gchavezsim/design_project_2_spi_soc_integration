----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 12/14/2026
-- Design Name: 
-- Module Name: tb_spi_controller_v1_0 - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: AXI4-Lite testbench for spi_controller_v1_0 
-- 
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.testing_pkg.all;

entity tb_spi_controller_v1_0 is
    CONSTANT AXI_CLK_PERIOD         : INTEGER := 8; -- ~125 MHz reference
    CONSTANT C_S00_AXI_DATA_WIDTH   : INTEGER := 32;
    CONSTANT C_S00_AXI_ADDR_WIDTH   : INTEGER := 5;

    -- Register Map (Byte Offsets)
    CONSTANT FPGA_REV_REG_ADDR      : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0000";
    CONSTANT SW_RST_REG_ADDR        : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0004";
    CONSTANT SPI_CTRL_REG_ADDR      : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0008";
    CONSTANT SPI_STATUS_REG_ADDR    : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_000C";
    CONSTANT SPI_TX_REG_ADDR        : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0010";
    CONSTANT SPI_RX_REG_ADDR        : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0014";
    CONSTANT SPI_CLK_DIV_REG_ADDR   : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"0000_0018";

    -- Status Bit Indices
    CONSTANT STATUS_BUSY_BIT        : INTEGER := 0;
    CONSTANT STATUS_DONE_BIT        : INTEGER := 1;
end tb_spi_controller_v1_0;

architecture Behavioral of tb_spi_controller_v1_0 is

    signal READ_VALUE       : STD_LOGIC_VECTOR(31 downto 0);
    signal ERRORS           : INTEGER;

    signal s00_axi_aclk     : std_logic;
    signal s00_axi_aresetn  : std_logic;
    signal s00_axi_awaddr   : std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
    signal s00_axi_awprot   : std_logic_vector(2 downto 0);
    signal s00_axi_awvalid  : std_logic;
    signal s00_axi_awready  : std_logic;
    signal s00_axi_wdata    : std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
    signal s00_axi_wstrb    : std_logic_vector((C_S00_AXI_DATA_WIDTH/8)-1 downto 0);
    signal s00_axi_wvalid   : std_logic;
    signal s00_axi_wready   : std_logic;
    signal s00_axi_bresp    : std_logic_vector(1 downto 0);
    signal s00_axi_bvalid   : std_logic;
    signal s00_axi_bready   : std_logic;
    signal s00_axi_araddr   : std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
    signal s00_axi_arprot   : std_logic_vector(2 downto 0);
    signal s00_axi_arvalid  : std_logic;
    signal s00_axi_arready  : std_logic;
    signal s00_axi_rdata    : std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
    signal s00_axi_rresp    : std_logic_vector(1 downto 0);
    signal s00_axi_rvalid   : std_logic;
    signal s00_axi_rready   : std_logic;

    signal sclk             : std_logic;
    signal cs_n             : std_logic;
    signal mosi             : std_logic;
    signal miso             : std_logic := '0';

begin

DUT : entity work.spi_controller_v1_0(arch_imp)
  generic map (
    C_S00_AXI_DATA_WIDTH => 32,
    C_S00_AXI_ADDR_WIDTH => 5
  )
  port map (
    sclk            => sclk,
    cs_n            => cs_n,
    mosi            => mosi,
    miso            => miso,
    s00_axi_aclk    => s00_axi_aclk,
    s00_axi_aresetn => s00_axi_aresetn,
    s00_axi_awaddr  => s00_axi_awaddr,
    s00_axi_awprot  => s00_axi_awprot,
    s00_axi_awvalid => s00_axi_awvalid,
    s00_axi_awready => s00_axi_awready,
    s00_axi_wdata   => s00_axi_wdata,
    s00_axi_wstrb   => s00_axi_wstrb,
    s00_axi_wvalid  => s00_axi_wvalid,
    s00_axi_wready  => s00_axi_wready,
    s00_axi_bresp   => s00_axi_bresp,
    s00_axi_bvalid  => s00_axi_bvalid,
    s00_axi_bready  => s00_axi_bready,
    s00_axi_araddr  => s00_axi_araddr,
    s00_axi_arprot  => s00_axi_arprot,
    s00_axi_arvalid => s00_axi_arvalid,
    s00_axi_arready => s00_axi_arready,
    s00_axi_rdata   => s00_axi_rdata,
    s00_axi_rresp   => s00_axi_rresp,
    s00_axi_rvalid  => s00_axi_rvalid,
    s00_axi_rready  => s00_axi_rready
  );

    ------------------------------------------------------------------------------
    -- Free running clock from the board
    ------------------------------------------------------------------------------
    clk_gen(s00_axi_aclk, 125.0e6);

    ------------------------------------------------------------------------------
    -- Simple SPI Mode 0 Loopback Slave (echoes MOSI onto MISO)
    ------------------------------------------------------------------------------
    miso <= mosi when cs_n = '0' else '0';

    ------------------------------------------------------------------------------
    -- Push button reset
    ------------------------------------------------------------------------------
    reset_process : process
    begin
        s00_axi_aresetn <= '1';
        wait for 50 ns;
        s00_axi_aresetn <= '0';
        wait for 100 ns;
        s00_axi_aresetn <= '1';
        wait;
    end process;

    ------------------------------------------------------------------------------
    -- Test case
    ------------------------------------------------------------------------------
------------------------------------------------------------------------------
    -- Test case
    ------------------------------------------------------------------------------
    test_case : process
        variable READ_VALUE : std_logic_vector(31 downto 0) := (others => '0');
    begin
        simulation_start(pads("SPI AXI"), 9);

        s00_axi_awaddr  <= (others => '0');
        s00_axi_awprot  <= (others => '0');
        s00_axi_awvalid <= '0';
        s00_axi_wdata   <= (others => '0');
        s00_axi_wstrb   <= x"F";
        s00_axi_wvalid  <= '0';
        s00_axi_bready  <= '0';
        s00_axi_araddr  <= (others => '0');
        s00_axi_arprot  <= (others => '0');
        s00_axi_arvalid <= '0';
        s00_axi_rready  <= '0';

        errors <= 0;
        wait for 120 ns;

        --------------------------------------------------------------------------
        -- Test 1 : Read FPGA revision and post-reset register defaults
        --------------------------------------------------------------------------
        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            FPGA_REV_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("FPGA Revision"), x"5200AAAA", x"5200AAAA", READ_VALUE);

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_STATUS_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("RESET STATUS"), x"00000000", x"00000000", READ_VALUE);

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_RX_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("RESET RX_DATA"), x"00000000", x"00000000", READ_VALUE);

        --------------------------------------------------------------------------
        -- Test 2 : Self-clearing SW_RST and write-only behavior
        --------------------------------------------------------------------------
        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SW_RST_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"00000001"
        );

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SW_RST_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("SW_RST SELF CLEAR"), x"00000000", x"00000000", READ_VALUE);

        --------------------------------------------------------------------------
        -- Test 3 : Read-only protection on FPGA_REV, STATUS, and RX_DATA
        --------------------------------------------------------------------------
        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            FPGA_REV_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"DEADBEEF"
        );
        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            FPGA_REV_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("REV RO"), x"5200AAAA", x"5200AAAA", READ_VALUE);

        --------------------------------------------------------------------------
        -- Test 4 : Configure CLK_DIV, TX_DATA, enable SPI, and start transfer
        --------------------------------------------------------------------------
        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SPI_CLK_DIV_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"00000004"
        );

        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SPI_TX_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"0000A55A"
        );

        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SPI_CTRL_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"00000003"
        );

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_CTRL_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("CTRL START CLR"), x"00000002", x"00000002", READ_VALUE);

        loop
            axi_read(
                s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
                s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
                SPI_STATUS_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
            );
            exit when READ_VALUE(STATUS_DONE_BIT) = '1';
        end loop;

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_STATUS_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("DONE CLR ON RD"), x"00000000", x"00000000", READ_VALUE);

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_RX_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("RX_DATA 1"), x"0000A55A", x"0000A55A", READ_VALUE);

        --------------------------------------------------------------------------
        -- Test 5 : Second transfer with new TX_DATA pattern
        --------------------------------------------------------------------------
        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SPI_TX_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"00001234"
        );

        axi_write(
            s00_axi_aclk, s00_axi_awaddr, s00_axi_awvalid, s00_axi_awready,
            s00_axi_wdata, s00_axi_wstrb, s00_axi_wvalid, s00_axi_wready,
            s00_axi_bresp, s00_axi_bvalid, s00_axi_bready,
            SPI_CTRL_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), x"00000003"
        );

        loop
            axi_read(
                s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
                s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
                SPI_STATUS_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
            );
            exit when READ_VALUE(STATUS_DONE_BIT) = '1';
        end loop;

        axi_read(
            s00_axi_aclk, s00_axi_araddr, s00_axi_arvalid, s00_axi_arready,
            s00_axi_rdata, s00_axi_rvalid, s00_axi_rready,
            SPI_RX_REG_ADDR(C_S00_AXI_ADDR_WIDTH-1 downto 0), READ_VALUE
        );
        compare(pads("RX_DATA 2"), x"00001234", x"00001234", READ_VALUE);

        simulation_done(0);
        wait;
    end process;

    ------------------------------------------------------------------------------
    -- Timeout Handler
    ------------------------------------------------------------------------------
    timeout_process : process
    begin
        wait for 500 us;
        report "FAIL: TIMEOUT";
        simulation_done(0);
    end process;

end Behavioral;