library ieee;
use ieee.std_logic_1164.all;

entity lcm2_fsm is
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        start    : in  std_logic;
        -- Sinyal Status
        zero_in  : in  std_logic;
        cnt_zero : in  std_logic;
        ge       : in  std_logic;
        -- Sinyal Kontrol
        xsel     : out std_logic;
        cntsel   : out std_logic;
        kpksel   : out std_logic;
        rsel     : out std_logic_vector(1 downto 0);
        qsel     : out std_logic_vector(1 downto 0);
        Lx       : out std_logic;
        Ly       : out std_logic;
        Lfpb     : out std_logic;
        Lcnt     : out std_logic;
        Lr       : out std_logic;
        Lq       : out std_logic;
        Lkpk     : out std_logic;
        done     : out std_logic
    );
end entity lcm2_fsm;

architecture rtl of lcm2_fsm is
    type state_type is (S0, S1, S2, S3);
    signal state, next_state : state_type;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= S0;
            else
                state <= next_state;
            end if;
        end if;
    end process;

    process(state, start, zero_in, cnt_zero, ge)
    begin
        xsel       <= '0';
        cntsel     <= '0';
        kpksel     <= '0';
        rsel       <= "00";
        qsel       <= "00";
        Lx         <= '0';
        Ly         <= '0';
        Lfpb       <= '0';
        Lcnt       <= '0';
        Lr         <= '0';
        Lq         <= '0';
        Lkpk       <= '0';
        done       <= '0';
        next_state <= state;

        case state is
            when S0 =>
                xsel <= '0';
                if start = '1' then
                    Lx         <= '1';
                    Ly         <= '1';
                    Lfpb       <= '1';
                    next_state <= S1;
                end if;

            when S1 =>
                rsel   <= "00";
                qsel   <= "00";
                cntsel <= '0';
                kpksel <= '0';
                if zero_in = '1' then
                    Lkpk       <= '1';
                    next_state <= S3;
                else
                    Lr         <= '1';
                    Lq         <= '1';
                    Lcnt       <= '1';
                    next_state <= S2;
                end if;

            when S2 =>
                if cnt_zero = '1' then
                    kpksel     <= '1';
                    Lkpk       <= '1';
                    next_state <= S3;
                else
                    xsel   <= '1';
                    Lx     <= '1';
                    cntsel <= '1';
                    Lcnt   <= '1';
                    Lr     <= '1';
                    Lq     <= '1';
                    if ge = '1' then
                        rsel <= "10";
                        qsel <= "10";
                    else
                        rsel <= "01";
                        qsel <= "01";
                    end if;
                    next_state <= S2;
                end if;

            when S3 =>
                done <= '1';
                if start = '0' then
                    next_state <= S0;
                end if;
        end case;
    end process;
end architecture rtl;