--------------------------------------------------------------------------------
-- File    : zero_detector.vhd
-- Project : GCD & LCM accelerator for three 16-bit unsigned integers
-- Target  : Altera Cyclone II (synthesizable, IEEE-1076, numeric_std)
--
-- RESET POLARITY (project-wide standard):
--   Reset is ACTIVE HIGH ('1') and SYNCHRONOUS (sampled inside rising_edge(Clk)).
--   This module is purely combinational and has no clock/reset; the note is
--   kept here for project consistency.
--
-- PURPOSE
--   Detects a zero operand on the external inputs (before Reg_A/B/C).
--   zero_flag = '1' when A = 0 OR B = 0 OR C = 0, otherwise '0'.
--   The flag goes to the control_unit (FSM) which decides the outputs.
--
-- PORTS
--   A, B, C   : in  std_logic_vector(15 downto 0)  unsigned operands
--   zero_flag : out std_logic                       '1' if any operand is 0
--
-- EDGE CASES
--   * Purely combinational: zero_flag follows the inputs without delay, so the
--     FSM should sample it only while A, B, C are stable (state S0 / Start).
--   * Metavalues ('U','X', ...) in simulation make the comparison false
--     (zero_flag = '0'); in hardware every bit is 0 or 1, so this is moot.
--   * Single concurrent assignment: no process, no latch.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity zero_detector is
    port (
        A         : in  std_logic_vector(15 downto 0);
        B         : in  std_logic_vector(15 downto 0);
        C         : in  std_logic_vector(15 downto 0);
        zero_flag : out std_logic
    );
end entity zero_detector;

architecture rtl of zero_detector is
begin
    zero_flag <= '1' when (unsigned(A) = 0) or
                          (unsigned(B) = 0) or
                          (unsigned(C) = 0)
                 else '0';
end architecture rtl;
