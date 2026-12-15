library ieee;
use ieee.std_logic_1164.all;

entity fpb_kpk_3bil_top is
    generic (
        N : positive := 16
    );
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        start   : in  std_logic;
        A_in    : in  std_logic_vector(N-1 downto 0);
        B_in    : in  std_logic_vector(N-1 downto 0);
        C_in    : in  std_logic_vector(N-1 downto 0);
        fpb_out : out std_logic_vector(N-1 downto 0);
        kpk_out : out std_logic_vector(3*N-1 downto 0);
        done    : out std_logic
    );
end entity fpb_kpk_3bil_top;

architecture structural of fpb_kpk_3bil_top is
    signal xsel                 : std_logic_vector(1 downto 0);
    signal ysel                 : std_logic;
    signal La, Lb, Lc, Ll1, Lg  : std_logic;
    signal Lfpb, Lkpk           : std_logic;
    signal gcd_start, lcm_start : std_logic;
    signal gcd_done, lcm_done   : std_logic;
begin
    U_DP : entity work.top3_datapath
        generic map (N => N)
        port map (
            clk       => clk,
            reset     => reset,
            A_in      => A_in,
            B_in      => B_in,
            C_in      => C_in,
            xsel      => xsel,
            ysel      => ysel,
            La        => La,
            Lb        => Lb,
            Lc        => Lc,
            Ll1       => Ll1,
            Lg        => Lg,
            Lfpb      => Lfpb,
            Lkpk      => Lkpk,
            gcd_start => gcd_start,
            lcm_start => lcm_start,
            gcd_done  => gcd_done,
            lcm_done  => lcm_done,
            fpb_out   => fpb_out,
            kpk_out   => kpk_out
        );

    U_CTRL : entity work.top3_fsm
        port map (
            clk       => clk,
            reset     => reset,
            start     => start,
            gcd_done  => gcd_done,
            lcm_done  => lcm_done,
            xsel      => xsel,
            ysel      => ysel,
            La        => La,
            Lb        => Lb,
            Lc        => Lc,
            Ll1       => Ll1,
            Lg        => Lg,
            Lfpb      => Lfpb,
            Lkpk      => Lkpk,
            gcd_start => gcd_start,
            lcm_start => lcm_start,
            done      => done
        );
end architecture structural;