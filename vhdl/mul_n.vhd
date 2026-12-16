library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mul_n is
    generic (
        WIDTH : positive := 16
    );
    port (
        a    : in  std_logic_vector(WIDTH-1 downto 0);
        b    : in  std_logic_vector(WIDTH-1 downto 0);
        prod : out std_logic_vector(2*WIDTH-1 downto 0)
    );
end entity mul_n;

architecture rtl of mul_n is
begin
    prod <= std_logic_vector(unsigned(a) * unsigned(b));
end architecture rtl;
