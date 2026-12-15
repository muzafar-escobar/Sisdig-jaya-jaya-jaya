library ieee;
use ieee.std_logic_1164.all;

entity btn_debounce is
    generic (
        DEBOUNCE_CLKS : positive := 1_000_000 -- 20 ms pada clock 50 MHz
    );
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        btn_n     : in  std_logic; -- Pushbutton board Cyclone II aktif-rendah
        pulse_out : out std_logic  -- Pulsa 1-siklus aktif-tinggi saat tombol ditekan
    );
end entity btn_debounce;

architecture rtl of btn_debounce is
    signal sync1, sync2   : std_logic := '1';
    signal stable_state   : std_logic := '1';
    signal prev_state     : std_logic := '1';
    signal cnt            : natural range 0 to DEBOUNCE_CLKS := 0;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                sync1        <= '1';
                sync2        <= '1';
                stable_state <= '1';
                prev_state   <= '1';
                cnt          <= 0;
                pulse_out    <= '0';
            else
                sync1 <= btn_n;
                sync2 <= sync1;

                if sync2 /= stable_state then
                    if cnt = DEBOUNCE_CLKS - 1 then
                        stable_state <= sync2;
                        cnt          <= 0;
                    else
                        cnt <= cnt + 1;
                    end if;
                else
                    cnt <= 0;
                end if;

                prev_state <= stable_state;
                -- Deteksi transisi '1' -> '0' (tombol baru ditekan)
                if prev_state = '1' and stable_state = '0' then
                    pulse_out <= '1';
                else
                    pulse_out <= '0';
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
