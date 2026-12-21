-------------------------------------------------------------------------------
-- Title      : Testing Package
-- Project    :
-------------------------------------------------------------------------------
-- File       : testing_pkg.vhd
-- Author     : Phil Tracton  <ptracton@gmail.com>
-- Company    : CSUN
-- Created    : 2023-08-19
-- Last update: 2023-10-27
-- Platform   : Modelsim on Linux
-- Standard   : VHDL'93/02
-------------------------------------------------------------------------------
-- Description:
-------------------------------------------------------------------------------
-- Copyright (c) 2023 CSUN
-------------------------------------------------------------------------------
-- Revisions  :
-- Date        Version  Author  Description
-- 2023-08-19  1.0      ptracton        Created
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use std.env.finish;

package testing_pkg is
  constant COUNTER       : integer := 10;
  constant STRING_LENGTH : integer := 32;

  shared variable test_fail    : boolean;
  shared variable test_done    : boolean;
  shared variable test_name    : string(32 downto 1);
  shared variable tests_ran    : integer;
  shared variable tests_to_run : integer;

  -- environment procedures
  procedure clk_gen(signal clk : out std_logic; constant FREQ : real);

  -- simulation support
  procedure simulation_start(constant str  : in string(32 downto 1); constant tests : in natural);
  procedure simulation_done(constant value :    natural);

  --! @brief Pad a short string to n characters length with a given character
  -- https://github.com/the-moog/vhdl_modular_blocks/tree/master
  function pads(constant s : string) return string;
  
  function sl_to_slv32(s : std_logic) return std_logic_vector;
  
  function slv16_to_slv32(v : std_logic_vector(15 downto 0)) return std_logic_vector;
  
  function nat_to_slv32(n : natural) return std_logic_vector;
  
  procedure print(msg      : string);

  -- results checking
  procedure compare(constant str      : in string;
                    constant minimum  : in std_logic_vector(31 downto 0);
                    constant maximum  : in std_logic_vector(31 downto 0);
                    constant measured : in std_logic_vector(31 downto 0)
                    );

  procedure write_sram(
    signal clk       : in  std_logic;
    signal ena       : out std_logic;
    signal wea       : out std_logic_vector(0 downto 0);
    signal addra     : out std_logic_vector(7 downto 0);
    signal dina      : out std_logic_vector(31 downto 0);
    constant address : in  std_logic_vector(7 downto 0);
    constant data    : in  std_logic_vector(31 downto 0)
    );

  procedure read_sram(
    signal clk       : in  std_logic;
    signal ena       : out std_logic;
    signal wea       : out std_logic_vector(0 downto 0);
    signal addra     : out std_logic_vector(7 downto 0);
    signal douta     : in  std_logic_vector(31 downto 0);
    constant address : in  std_logic_vector(7 downto 0);
    signal data      : out std_logic_vector(31 downto 0)
    );


  procedure write_character(
    signal clk     : in  std_logic;
    signal tx_dv   : out std_logic;
    signal tx_byte : out std_logic_vector(7 downto 0);
    constant byte  : in  std_logic_vector(7 downto 0)
    );

  procedure read_character(
    signal rx_dv   : in  std_logic;
    signal rx_byte : in  std_logic_vector(7 downto 0);
    signal byte    : out std_logic_vector(7 downto 0)
    );

  procedure write_fifo(
    signal clk    : in  std_logic;
    signal wr_en  : out std_logic;
    signal din    : out std_logic_vector;
    constant data : in  std_logic_vector
    );

  procedure read_fifo(
    signal clk   : in  std_logic;
    signal rd_en : out std_logic;
    constant clock_delay : in NATURAL range 0 to 8;
    signal dout  : in  std_logic_vector;
    signal data  : out std_logic_vector
    );
    
procedure axi_write(
    signal clk       : in  std_logic;
    signal awaddr    : out std_logic_vector;
    signal awvalid   : out std_logic;
    signal awready   : in  std_logic;
    signal wdata     : out std_logic_vector(31 downto 0);
    signal wstrb     : out std_logic_vector(3 downto 0);
    signal wvalid    : out std_logic;
    signal wready    : in  std_logic;
    signal bresp     : in  std_logic_vector(1 downto 0);
    signal bvalid    : in  std_logic;
    signal bready    : out std_logic;
    constant addr    : in  std_logic_vector;
    constant data    : in  std_logic_vector(31 downto 0)
    );

  procedure axi_read(
    signal clk       : in  std_logic;
    signal araddr    : out std_logic_vector;
    signal arvalid   : out std_logic;
    signal arready   : in  std_logic;
    signal rdata     : in  std_logic_vector(31 downto 0);
    signal rvalid    : in  std_logic;
    signal rready    : out std_logic;
    constant addr    : in  std_logic_vector;
    variable data    : out std_logic_vector(31 downto 0)
    );

end testing_pkg;

package body testing_pkg is
  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure simulation_done(constant value : natural) is
  begin
    -- if we have signalled fail or have executed the wrong number
    -- of test cases we have FAILED to test
    if (test_fail = true) then
      print(LF & "Test cases failed");
      print("TEST FAILED");
    elsif (tests_ran /= tests_to_run) then
      print(LF & "Incorrect number of test cases");
      print("TEST FAILED");
    else
      print(LF & "TEST PASSED");
    end if;
    finish;
  end procedure;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure simulation_start(constant str : in string(32 downto 1); constant tests : in natural) is
  begin
    test_name    := str;
    test_fail    := false;
    test_done    := false;
    tests_ran    := 0;
    tests_to_run := tests;
    print(LF & "STARTING " & test_name & LF);
    print("#   | TEST                             |  MIN     | MAX      | Measure  | Status ");
    print("---------------------------------------------------------------------------------");
  end procedure;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure print(msg : string) is
    variable l : line;
  begin
    write(l, msg);
    writeline(output, l);
  end procedure;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure compare(constant str      : in string;
                    constant minimum  : in std_logic_vector(31 downto 0);
                    constant maximum  : in std_logic_vector(31 downto 0);
                    constant measured : in std_logic_vector(31 downto 0)
                    ) is
    variable pass_fail : string(3 downto 0);
  begin
    pass_fail := "PASS";

    if (measured < minimum) or (measured > maximum) then
      --assert (measured < minimum) report str severity error;
      --assert (measured > maximum) report str severity error;
      test_fail := true;
      pass_fail := "FAIL";
    end if;
    print(to_string(tests_ran) & " | " & str & " | " & to_hstring(minimum) & " | " & to_hstring(maximum) & " | " & to_hstring(measured) & " | " &pass_fail);
    tests_ran := tests_ran + 1;
  end procedure;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  function pads(constant s : string) return string is
    variable temp    : string(1 to STRING_LENGTH);
    constant padchar : character := ' ';
  begin
    if STRING_LENGTH > s'length then
      temp(1 to s'length)                 := s;
      temp(s'length + 1 to STRING_LENGTH) := (others => padchar);
    else
      temp := s(1 to STRING_LENGTH);
    end if;
    return temp;
  end function;
  
  function sl_to_slv32(s : std_logic) return std_logic_vector is
    variable res : std_logic_vector(31 downto 0) := (others => '0');
  begin
    if s = '1' then
      res(0) := '1';
    end if;
    return res;
  end function;

  function slv16_to_slv32(v : std_logic_vector(15 downto 0)) return std_logic_vector is
    variable res : std_logic_vector(31 downto 0) := (others => '0');
  begin
    res(15 downto 0) := v;
    return res;
  end function;
  
  function nat_to_slv32(n : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(n, 32));
  end function;

  ------------------------------------------------------------------------------
  --
  -- https://stackoverflow.com/questions/17904514/vhdl-how-should-i-create-a-clock-in-a-testbench
  -- Procedure for clock generation
  -- 
  ------------------------------------------------------------------------------
  procedure clk_gen(signal clk : out std_logic; constant FREQ : real) is
    constant PERIOD    : time := 1 sec / FREQ;        -- Full period
    constant HIGH_TIME : time := PERIOD / 2;          -- High time
    constant LOW_TIME  : time := PERIOD - HIGH_TIME;  -- Low time; always >= HIGH_TIME
  begin
    -- Check the arguments
    assert (HIGH_TIME /= 0 fs) report "clk_plain: High time is zero; time resolution to large for frequency" severity failure;
    -- Generate a clock cycle
    loop
      clk <= '1';
      wait for HIGH_TIME;
      clk <= '0';
      wait for LOW_TIME;
    end loop;
  end procedure;

  ------------------------------------------------------------------------------
  --
  -- https://community.intel.com/t5/Programmable-Devices/conversion-of-std-logic-NOT-std-logic-vector-to-integer/td-p/106144
  -- 
  ------------------------------------------------------------------------------
  function to_integer(s : std_logic) return natural is
  begin
    if s = '1' then
      return 1;
    else
      return 0;
    end if;
  end function;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure write_sram(
    signal clk       : in  std_logic;
    signal ena       : out std_logic;
    signal wea       : out std_logic_vector(0 downto 0);
    signal addra     : out std_logic_vector(7 downto 0);
    signal dina      : out std_logic_vector(31 downto 0);
    constant address : in  std_logic_vector(7 downto 0);
    constant data    : in  std_logic_vector(31 downto 0))
  is
  begin

    wait until rising_edge(clk);
    ena   <= '1';
    wea   <= "1";
    addra <= address;
    dina  <= data;
    wait until rising_edge(clk);
    ena   <= '0';
    wea   <= "0";
  --addra <= (others => '0');
  --dina  <= (others => '0');
  end procedure;

  ------------------------------------------------------------------------------
  --
  --
  -- 
  ------------------------------------------------------------------------------
  procedure read_sram(
    signal clk       : in  std_logic;
    signal ena       : out std_logic;
    signal wea       : out std_logic_vector(0 downto 0);
    signal addra     : out std_logic_vector(7 downto 0);
    signal douta     : in  std_logic_vector(31 downto 0);
    constant address : in  std_logic_vector(7 downto 0);
    signal data      : out std_logic_vector(31 downto 0)
    ) is
  begin

    wait until rising_edge(clk);
    ena   <= '1';
    wea   <= "0";
    addra <= address;
    wait until rising_edge(clk);
    wait until falling_edge(clk);
    ena   <= '0';
    wea   <= "0";
    data  <= douta;

  end procedure;

  procedure write_character(
    signal clk     : in  std_logic;
    signal tx_dv   : out std_logic;
    signal tx_byte : out std_logic_vector(7 downto 0);
    constant byte  : in  std_logic_vector(7 downto 0)
    ) is
  begin
    wait until rising_edge(clk);
    tx_dv   <= '1';
    tx_byte <= byte;
    wait until rising_edge(clk);
    tx_dv   <= '0';
  end procedure;

  procedure read_character(
    signal rx_dv   : in  std_logic;
    signal rx_byte : in  std_logic_vector(7 downto 0);
    signal byte    : out std_logic_vector(7 downto 0)
    ) is
  begin
    wait until rx_dv = '1';
    byte <= rx_byte;
  end procedure;

  procedure write_fifo(signal clk    : in  std_logic;
                       signal wr_en  : out std_logic;
                       signal din    : out std_logic_vector;
                       constant data : in  std_logic_vector
                       
                       ) is
  begin
    wait until rising_edge(clk);
    wr_en <= '1';
    din   <= data;
    wait until rising_edge(clk);
    wr_en <= '0';
    din   <= (others => '0');

  end procedure;

  procedure read_fifo(
    signal clk         : in  std_logic;
    signal rd_en       : out std_logic;
    constant clock_delay : in NATURAL range 0 to 8;
    signal dout        : in  std_logic_vector;
    signal data        : out std_logic_vector
    ) is
  begin
    wait until rising_edge(clk);
    rd_en <= '1';
    wait until rising_edge(clk);
    rd_en <= '0';
    if clock_delay > 1 then
        for i in 1 to clock_delay - 1 loop
            wait until rising_edge(clk);
        end loop;
    end if;
    wait for 1 ns;
    data  <= dout;

  end procedure;
  
procedure axi_write(
    signal clk       : in  std_logic;
    signal awaddr    : out std_logic_vector;
    signal awvalid   : out std_logic;
    signal awready   : in  std_logic;
    signal wdata     : out std_logic_vector(31 downto 0);
    signal wstrb     : out std_logic_vector(3 downto 0);
    signal wvalid    : out std_logic;
    signal wready    : in  std_logic;
    signal bresp     : in  std_logic_vector(1 downto 0);
    signal bvalid    : in  std_logic;
    signal bready    : out std_logic;
    constant addr    : in  std_logic_vector;
    constant data    : in  std_logic_vector(31 downto 0)
    ) is
    variable aw_done : boolean := false;
    variable w_done  : boolean := false;
  begin
    wait until rising_edge(clk);
    awaddr  <= addr;
    awvalid <= '1';
    wdata   <= data;
    wstrb   <= (others => '1');
    wvalid  <= '1';
    bready  <= '1';

    loop
      wait until rising_edge(clk);
      if (awvalid = '1') and (awready = '1') then
        aw_done := true;
        awvalid <= '0';
      end if;
      if (wvalid = '1') and (wready = '1') then
        w_done := true;
        wvalid <= '0';
      end if;
      exit when aw_done and w_done;
    end loop;

    wait until rising_edge(clk) and (bvalid = '1');
    if bresp /= "00" then
      print("WARNING: AXI write BRESP = " & integer'image(to_integer(unsigned(bresp))));
    end if;
    bready <= '0';
  end procedure;

  procedure axi_read(
    signal clk       : in  std_logic;
    signal araddr    : out std_logic_vector;
    signal arvalid   : out std_logic;
    signal arready   : in  std_logic;
    signal rdata     : in  std_logic_vector(31 downto 0);
    signal rvalid    : in  std_logic;
    signal rready    : out std_logic;
    constant addr    : in  std_logic_vector;
    variable data    : out std_logic_vector(31 downto 0)
    ) is
  begin
    wait until rising_edge(clk);
    araddr  <= addr;
    arvalid <= '1';
    rready  <= '1';

    wait until rising_edge(clk) and (arready = '1');
    arvalid <= '0';

    wait until rising_edge(clk) and (rvalid = '1');
    data   := rdata;
    rready <= '0';
  end procedure;
  
end testing_pkg;