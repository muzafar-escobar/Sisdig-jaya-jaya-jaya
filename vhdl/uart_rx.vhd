library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    generic (
        CLK_FREQ  : positive := 50_000_000;
        BAUD_RATE : positive := 115_200
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        rx       : in  std_logic;
        rx_data  : out std_logic_vector(7 downto 0);
        rx_valid : out std_logic
    );
end entity uart_rx;

architecture rtl of uart_rx is
    constant CLKS_PER_BIT : positive := CLK_FREQ / BAUD_RATE;
    type state_type is (RX_IDLE, RX_START, RX_DATA_BITS, RX_STOP, RX_WAIT_IDLE);
    signal state    : state_type := RX_IDLE;
    signal rx_sync1 : std_logic := '1';
    signal rx_sync2 : std_logic := '1';
    signal clk_cnt  : natural range 0 to CLKS_PER_BIT-1 := 0;
    signal bit_idx  : natural range 0 to 7 := 0;
    signal rx_shift : std_logic_vector(7 downto 0) := (others => '0');
begin
    -- Sinkronisasi 2-FF untuk mencegah metastabilitas
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                rx_sync1 <= '1';
                rx_sync2 <= '1';
            else
                rx_sync1 <= rx;
                rx_sync2 <= rx_sync1;
            end if;
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state    <= RX_IDLE;
                clk_cnt  <= 0;
                bit_idx  <= 0;
                rx_shift <= (others => '0');
                rx_data  <= (others => '0');
                rx_valid <= '0';
            else
                rx_valid <= '0';
                case state is
                    when RX_IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if rx_sync2 = '0' then
                            state <= RX_START;
                        end if;

                    when RX_START =>
                        if clk_cnt = (CLKS_PER_BIT / 2) - 1 then
                            if rx_sync2 = '0' then
                                clk_cnt <= 0;
                                state   <= RX_DATA_BITS;
                            else
                                state <= RX_IDLE;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when RX_DATA_BITS =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            clk_cnt           <= 0;
                            rx_shift(bit_idx) <= rx_sync2;
                            if bit_idx = 7 then
                                bit_idx <= 0;
                                state   <= RX_STOP;
                            else
                                bit_idx <= bit_idx + 1;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;

                    when RX_STOP =>
                        if clk_cnt = CLKS_PER_BIT - 1 then
                            if rx_sync2 = '1' then
                                rx_data  <= rx_shift;
                                rx_valid <= '1';
                                state    <= RX_IDLE;
                            else
                                state <= RX_WAIT_IDLE;
                            end if;
                        else
                            clk_cnt <= clk_cnt + 1;
                        end if;
                    when RX_WAIT_IDLE =>
                        clk_cnt <= 0;
                        bit_idx <= 0;
                        if rx_sync2 = '1' then
                            state <= RX_IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
