library ieee;
use ieee.std_logic_1164.all;

entity mux2to1 is
    generic (
        WIDTH : positive := 16
    );
    port (
        sel : in  std_logic;
        d0  : in  std_logic_vector(WIDTH-1 downto 0);
        d1  : in  std_logic_vector(WIDTH-1 downto 0);
        y   : out std_logic_vector(WIDTH-1 downto 0)
    );
end entity mux2to1;

architecture rtl of mux2to1 is
begin
    y <= d0 when sel = '0' else d1;
end architecture rtl;
