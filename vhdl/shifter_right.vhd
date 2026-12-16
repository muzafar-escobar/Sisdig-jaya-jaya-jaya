library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity shifter_right is
    generic (
        WIDTH : positive := 16
    );
    port (
        data_in  : in  std_logic_vector(WIDTH-1 downto 0);
        shamt    : in  natural range 0 to WIDTH;
        data_out : out std_logic_vector(WIDTH-1 downto 0)
    );
end entity shifter_right;

architecture rtl of shifter_right is
begin
    data_out <= std_logic_vector(shift_right(unsigned(data_in), shamt));
end architecture rtl;
