library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bin_to_bcd is
    generic (
        BIN_WIDTH  : positive := 48;
        BCD_DIGITS : positive := 15
    );
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        start   : in  std_logic;
        bin_in  : in  std_logic_vector(BIN_WIDTH-1 downto 0);
        bcd_out : out std_logic_vector(BCD_DIGITS*4-1 downto 0);
        done    : out std_logic
    );
end entity bin_to_bcd;

architecture rtl of bin_to_bcd is
    constant TOTAL_W : positive := BCD_DIGITS*4 + BIN_WIDTH;
    type state_type is (IDLE, RUN, FINISH);
    signal state     : state_type := IDLE;
    signal shift_reg : unsigned(TOTAL_W-1 downto 0) := (others => '0');
    signal bit_cnt   : natural range 0 to BIN_WIDTH := 0;
begin
    process(clk)
        variable v_shift : unsigned(TOTAL_W-1 downto 0);
        variable nibble  : unsigned(3 downto 0);
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state     <= IDLE;
                shift_reg <= (others => '0');
                bit_cnt   <= 0;
                bcd_out   <= (others => '0');
                done      <= '0';
            else
                case state is
                    when IDLE =>
                        done <= '0';
                        if start = '1' then
                            shift_reg                          <= (others => '0');
                            shift_reg(BIN_WIDTH-1 downto 0)    <= unsigned(bin_in);
                            bit_cnt                            <= 0;
                            state                              <= RUN;
                        end if;

                    when RUN =>
                        v_shift := shift_reg;
                        -- Tambah 3 pada setiap digit BCD >= 5 sebelum geser kiri
                        for d in 0 to BCD_DIGITS-1 loop
                            nibble := v_shift(BIN_WIDTH + d*4 + 3 downto BIN_WIDTH + d*4);
                            if nibble >= 5 then
                                nibble := nibble + 3;
                                v_shift(BIN_WIDTH + d*4 + 3 downto BIN_WIDTH + d*4) := nibble;
                            end if;
                        end loop;

                        v_shift   := shift_left(v_shift, 1);
                        shift_reg <= v_shift;

                        if bit_cnt = BIN_WIDTH - 1 then
                            bcd_out <= std_logic_vector(v_shift(TOTAL_W-1 downto BIN_WIDTH));
                            state   <= FINISH;
                        else
                            bit_cnt <= bit_cnt + 1;
                        end if;

                    when FINISH =>
                        if start = '0' then
                            done  <= '0';
                            state <= IDLE;
                        else
                            done  <= '1';
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
