library ieee;
use ieee.std_logic_1164.all;

entity gcd2_fsm is
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        start   : in  std_logic;
        -- Sinyal Status
        zero_in : in  std_logic;
        eq      : in  std_logic;
        gt      : in  std_logic;
        -- Sinyal Kontrol
        xsel    : out std_logic_vector(1 downto 0);
        ysel    : out std_logic_vector(1 downto 0);
        zsel    : out std_logic;
        Lx      : out std_logic;
        Ly      : out std_logic;
        Lshift  : out std_logic;
        Lz      : out std_logic;
        done    : out std_logic
    );
end entity gcd2_fsm;

architecture rtl of gcd2_fsm is
    type state_type is (S0, S1, S2, S3, S4);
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

    process(state, start, zero_in, eq, gt)
    begin
        xsel       <= "00";
        ysel       <= "00";
        zsel       <= '0';
        Lx         <= '0';
        Ly         <= '0';
        Lshift     <= '0';
        Lz         <= '0';
        done       <= '0';
        next_state <= state;

        case state is
            when S0 =>
                xsel <= "00";
                ysel <= "00";
                if start = '1' then
                    Lx         <= '1';
                    Ly         <= '1';
                    next_state <= S1;
                end if;

            when S1 =>
                zsel <= '0';
                if zero_in = '1' then
                    Lz         <= '1';
                    next_state <= S4;
                else
                    Lshift     <= '1';
                    next_state <= S2;
                end if;

            when S2 =>
                xsel       <= "01";
                ysel       <= "01";
                Lx         <= '1';
                Ly         <= '1';
                next_state <= S3;

            when S3 =>
                zsel <= '1';
                if eq = '1' then
                    Lz         <= '1';
                    next_state <= S4;
                elsif gt = '1' then
                    xsel       <= "10";
                    Lx         <= '1';
                    next_state <= S2;
                else
                    ysel       <= "10";
                    Ly         <= '1';
                    next_state <= S2;
                end if;

            when S4 =>
                done <= '1';
                if start = '0' then
                    next_state <= S0;
                end if;
        end case;
    end process;
end architecture rtl;