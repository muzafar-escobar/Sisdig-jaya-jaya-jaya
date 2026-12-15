library ieee;
use ieee.std_logic_1164.all;

entity gcd2_top is
    generic (
        N : positive := 16
    );
    port (
        clk   : in  std_logic;
        reset : in  std_logic;
        start : in  std_logic;
        x_in  : in  std_logic_vector(N-1 downto 0);
        y_in  : in  std_logic_vector(N-1 downto 0);
        z     : out std_logic_vector(N-1 downto 0);
        done  : out std_logic
    );
end entity gcd2_top;

architecture structural of gcd2_top is
    signal xsel, ysel         : std_logic_vector(1 downto 0);
    signal zsel               : std_logic;
    signal Lx, Ly, Lshift, Lz : std_logic;
    signal zero_in, eq, gt    : std_logic;
begin
    U_DP : entity work.gcd2_datapath
        generic map (N => N)
        port map (
            clk     => clk,
            reset   => reset,
            x_in    => x_in,
            y_in    => y_in,
            xsel    => xsel,
            ysel    => ysel,
            zsel    => zsel,
            Lx      => Lx,
            Ly      => Ly,
            Lshift  => Lshift,
            Lz      => Lz,
            zero_in => zero_in,
            eq      => eq,
            gt      => gt,
            z       => z
        );

    U_CTRL : entity work.gcd2_fsm
        port map (
            clk     => clk,
            reset   => reset,
            start   => start,
            zero_in => zero_in,
            eq      => eq,
            gt      => gt,
            xsel    => xsel,
            ysel    => ysel,
            zsel    => zsel,
            Lx      => Lx,
            Ly      => Ly,
            Lshift  => Lshift,
            Lz      => Lz,
            done    => done
        );
end architecture structural;