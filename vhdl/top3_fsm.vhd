library ieee;
use ieee.std_logic_1164.all;

entity top3_fsm is
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        start     : in  std_logic;
        -- Sinyal Status
        gcd_done  : in  std_logic;
        lcm_done  : in  std_logic;
        -- Sinyal Kontrol
        xsel      : out std_logic_vector(1 downto 0);
        ysel      : out std_logic;
        La        : out std_logic;
        Lb        : out std_logic;
        Lc        : out std_logic;
        Ll1       : out std_logic;
        Lg        : out std_logic;
        Lfpb      : out std_logic;
        Lkpk      : out std_logic;
        gcd_start : out std_logic;
        lcm_start : out std_logic;
        done      : out std_logic
    );
end entity top3_fsm;

architecture rtl of top3_fsm is
    type state_type is (S0, S1, S2, S3, S4, S5, S6, S7, S8, S9, S10, S11);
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

    process(state, start, gcd_done, lcm_done)
    begin
        xsel       <= "00";
        ysel       <= '0';
        La         <= '0';
        Lb         <= '0';
        Lc         <= '0';
        Ll1        <= '0';
        Lg         <= '0';
        Lfpb       <= '0';
        Lkpk       <= '0';
        gcd_start  <= '0';
        lcm_start  <= '0';
        done       <= '0';
        next_state <= state;

        case state is
            when S0 =>
                xsel <= "00";
                ysel <= '0';
                if start = '1' then
                    La         <= '1';
                    Lb         <= '1';
                    Lc         <= '1';
                    next_state <= S1;
                end if;

            when S1 =>
                xsel      <= "00";
                ysel      <= '0';
                gcd_start <= '1';
                if gcd_done = '1' then
                    Lg         <= '1';
                    next_state <= S2;
                end if;

            when S2 =>
                xsel      <= "00";
                ysel      <= '0';
                gcd_start <= '0';
                if gcd_done = '0' then
                    next_state <= S3;
                end if;

            when S3 =>
                xsel      <= "00";
                ysel      <= '0';
                lcm_start <= '1';
                if lcm_done = '1' then
                    Ll1        <= '1';
                    next_state <= S4;
                end if;

            when S4 =>
                xsel      <= "00";
                ysel      <= '0';
                lcm_start <= '0';
                if lcm_done = '0' then
                    next_state <= S5;
                end if;

            when S5 =>
                xsel      <= "01";
                ysel      <= '1';
                gcd_start <= '1';
                if gcd_done = '1' then
                    Lfpb       <= '1';
                    next_state <= S6;
                end if;

            when S6 =>
                xsel      <= "01";
                ysel      <= '1';
                gcd_start <= '0';
                if gcd_done = '0' then
                    next_state <= S7;
                end if;

            when S7 =>
                xsel      <= "10";
                ysel      <= '1';
                gcd_start <= '1';
                if gcd_done = '1' then
                    Lg         <= '1';
                    next_state <= S8;
                end if;

            when S8 =>
                xsel      <= "10";
                ysel      <= '1';
                gcd_start <= '0';
                if gcd_done = '0' then
                    next_state <= S9;
                end if;

            when S9 =>
                xsel      <= "10";
                ysel      <= '1';
                lcm_start <= '1';
                if lcm_done = '1' then
                    Lkpk       <= '1';
                    next_state <= S10;
                end if;

            when S10 =>
                lcm_start <= '0';
                if lcm_done = '0' then
                    next_state <= S11;
                end if;

            when S11 =>
                done <= '1';
                if start = '0' then
                    next_state <= S0;
                end if;
        end case;
    end process;
end architecture rtl;