library ieee;
use ieee.std_logic_1164.all;

entity lcm2_top is
    generic (
        N : positive := 16
    );
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        start   : in  std_logic;
        x_in    : in  std_logic_vector(N-1 downto 0);
        y_in    : in  std_logic_vector(N-1 downto 0);
        fpb_in  : in  std_logic_vector(N-1 downto 0);
        kpk_out : out std_logic_vector(2*N-1 downto 0);
        done    : out std_logic
    );
end entity lcm2_top;

architecture structural of lcm2_top is
    signal xsel, cntsel, kpksel  : std_logic;
    signal rsel, qsel            : std_logic_vector(1 downto 0);
    signal Lx, Ly, Lfpb, Lcnt    : std_logic;
    signal Lr, Lq, Lkpk          : std_logic;
    signal zero_in, cnt_zero, ge : std_logic;
begin
    U_DP : entity work.lcm2_datapath
        generic map (N => N)
        port map (
            clk      => clk,
            reset    => reset,
            x_in     => x_in,
            y_in     => y_in,
            fpb_in   => fpb_in,
            xsel     => xsel,
            cntsel   => cntsel,
            kpksel   => kpksel,
            rsel     => rsel,
            qsel     => qsel,
            Lx       => Lx,
            Ly       => Ly,
            Lfpb     => Lfpb,
            Lcnt     => Lcnt,
            Lr       => Lr,
            Lq       => Lq,
            Lkpk     => Lkpk,
            zero_in  => zero_in,
            cnt_zero => cnt_zero,
            ge       => ge,
            kpk_out  => kpk_out
        );

    U_CTRL : entity work.lcm2_fsm
        port map (
            clk      => clk,
            reset    => reset,
            start    => start,
            zero_in  => zero_in,
            cnt_zero => cnt_zero,
            ge       => ge,
            xsel     => xsel,
            cntsel   => cntsel,
            kpksel   => kpksel,
            rsel     => rsel,
            qsel     => qsel,
            Lx       => Lx,
            Ly       => Ly,
            Lfpb     => Lfpb,
            Lcnt     => Lcnt,
            Lr       => Lr,
            Lq       => Lq,
            Lkpk     => Lkpk,
            done     => done
        );
end architecture structural;