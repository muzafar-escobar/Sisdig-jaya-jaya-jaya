library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity comp_n is
    generic (
        WIDTH : positive := 16
    );
    port (
        a  : in  std_logic_vector(WIDTH-1 downto 0);
        b  : in  std_logic_vector(WIDTH-1 downto 0);
        eq : out std_logic;
        gt : out std_logic;
        ge : out std_logic;
        lt : out std_logic
    );
end entity comp_n;

architecture rtl of comp_n is
begin
    eq <= '1' when unsigned(a) =  unsigned(b) else '0';
    gt <= '1' when unsigned(a) >  unsigned(b) else '0';
    ge <= '1' when unsigned(a) >= unsigned(b) else '0';
    lt <= '1' when unsigned(a) <  unsigned(b) else '0';
end architecture rtl;
