library ieee;
use ieee.std_logic_1164.all;

entity ctz_unit is
    generic (
        N : positive := 16
    );
    port (
        data_in : in  std_logic_vector(N-1 downto 0);
        k_out   : out natural range 0 to N
    );
end entity ctz_unit;

architecture rtl of ctz_unit is
begin
    process(data_in)
        variable cnt : natural range 0 to N;
    begin
        cnt := 0;
        for i in 0 to N-1 loop
            if data_in(i) = '0' then
                cnt := cnt + 1;
            else
                exit;
            end if;
        end loop;
        k_out <= cnt;
    end process;
end architecture rtl;