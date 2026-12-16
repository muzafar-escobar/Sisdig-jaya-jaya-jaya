library ieee;
use ieee.std_logic_1164.all;

entity reg_en is
    generic (
        WIDTH : positive := 16
    );
    port (
        clk   : in  std_logic;
        reset : in  std_logic;
        en    : in  std_logic;
        d     : in  std_logic_vector(WIDTH-1 downto 0);
        q     : out std_logic_vector(WIDTH-1 downto 0)
    );
end entity reg_en;

architecture rtl of reg_en is
    signal q_reg : std_logic_vector(WIDTH-1 downto 0) := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                q_reg <= (others => '0');
            elsif en = '1' then
                q_reg <= d;
            end if;
        end if;
    end process;

    q <= q_reg;
end architecture rtl;
