library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
    generic (
        CLK_FREQ  : positive := 50_000_000;
        BAUD_RATE : positive := 115_200
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        tx_start : in  std_logic;
        tx_data  : in  std_logic_vector(7 downto 0);
        tx       : out std_logic;
        tx_busy  : out std_logic
    );
end entity uart_tx;

architecture rtl of uart_tx is
    constant CLKS_PER_BIT : positive := CLK_FREQ / BAUD_RATE;
    type state_type is (TX_IDLE, TX_START_BIT, TX_DATA_BITS, TX_STOP_BIT);
    signal state    : state_type := TX_IDLE;
    signal clk_cnt  : natural range 0 to CLKS_PER_BIT-1 := 0;
    signal bit_idx  : natural range 0 to 7 := 0;
    signal tx_shift : std_logic_vector(7 downto 0) := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state    <= TX_IDLE;
                clk_cnt  <= 0;
                bit_idx  <= 0;
                tx_shift <= (others => '0');
                tx       <= '1';
                tx_busy  <= '0';
            else
                case state is
                    when TX_IDLE =>
                        tx      <= '1';
                        tx_busy <= '0';
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if tx_start = '1' then
                            tx_shift <= tx_data;
                            tx_busy  <= '1';
                            state    <= TX_START_BIT;
                        end if;

                    when TX_START_BIT =>
                        tx      <= '0';
                        tx_busy <= '1';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            state   <= TX_DATA_BITS;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when TX_DATA_BITS =>
                        tx      <= tx_shift(bit_idx);
                        tx_busy <= '1';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            if bit_idx = 7 then
                                bit_idx <= 0;
                                state   <= TX_STOP_BIT;
                            else
                                bit_idx <= bit_idx + 1;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when TX_STOP_BIT =>
                        tx      <= '1';
                        tx_busy <= '1';
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt <= 0;
                            tx_busy <= '0';
                            state   <= TX_IDLE;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
