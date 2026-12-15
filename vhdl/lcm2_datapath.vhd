library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcm2_datapath is
    generic (
        N : positive := 16
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        x_in     : in  std_logic_vector(N-1 downto 0);
        y_in     : in  std_logic_vector(N-1 downto 0);
        fpb_in   : in  std_logic_vector(N-1 downto 0);
        -- Sinyal Kontrol
        xsel     : in  std_logic;
        cntsel   : in  std_logic;
        kpksel   : in  std_logic;
        rsel     : in  std_logic_vector(1 downto 0);
        qsel     : in  std_logic_vector(1 downto 0);
        Lx       : in  std_logic;
        Ly       : in  std_logic;
        Lfpb     : in  std_logic;
        Lcnt     : in  std_logic;
        Lr       : in  std_logic;
        Lq       : in  std_logic;
        Lkpk     : in  std_logic;
        -- Sinyal Status
        zero_in  : out std_logic;
        cnt_zero : out std_logic;
        ge       : out std_logic;
        -- Keluaran Data
        kpk_out  : out std_logic_vector(2*N-1 downto 0)
    );
end entity lcm2_datapath;

architecture structural of lcm2_datapath is
    component mux2to1 is
        generic (
            WIDTH : positive := 16
        );
        port (
            sel : in  std_logic;
            d0  : in  std_logic_vector(WIDTH-1 downto 0);
            d1  : in  std_logic_vector(WIDTH-1 downto 0);
            y   : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component mux3to1 is
        generic (
            WIDTH : positive := 16
        );
        port (
            sel : in  std_logic_vector(1 downto 0);
            d0  : in  std_logic_vector(WIDTH-1 downto 0);
            d1  : in  std_logic_vector(WIDTH-1 downto 0);
            d2  : in  std_logic_vector(WIDTH-1 downto 0);
            y   : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    -- Register Datapath
    signal reg_x, reg_y, reg_fpb : unsigned(N-1 downto 0);
    signal reg_r, reg_q          : unsigned(N-1 downto 0);
    signal reg_count             : unsigned(N-1 downto 0);
    signal reg_kpk               : unsigned(2*N-1 downto 0);

    -- Sinyal Aritmetika Antara
    signal r_next, r_sub         : unsigned(N downto 0);
    signal x_shl                 : std_logic_vector(N-1 downto 0);
    signal cnt_init, cnt_dec     : std_logic_vector(N-1 downto 0);
    signal r_zero, r_pass, r_diff : std_logic_vector(N-1 downto 0);
    signal q_zero, q_shl0, q_shl1 : std_logic_vector(N-1 downto 0);
    signal kpk_zero, kpk_prod    : std_logic_vector(2*N-1 downto 0);

    -- Keluaran Mux
    signal mux_x_out, mux_cnt_out : std_logic_vector(N-1 downto 0);
    signal mux_r_out, mux_q_out   : std_logic_vector(N-1 downto 0);
    signal mux_kpk_out            : std_logic_vector(2*N-1 downto 0);
begin
    -- Aritmetika Pembagi Restoring & Pengali
    r_next   <= reg_r & reg_x(N-1);
    r_sub    <= r_next - ('0' & reg_fpb);
    x_shl    <= std_logic_vector(reg_x(N-2 downto 0) & '0');

    cnt_init <= std_logic_vector(to_unsigned(N, N));
    cnt_dec  <= std_logic_vector(reg_count - 1) when reg_count > 0 else (others => '0');

    r_zero   <= (others => '0');
    r_pass   <= std_logic_vector(r_next(N-1 downto 0));
    r_diff   <= std_logic_vector(r_sub(N-1 downto 0));

    q_zero   <= (others => '0');
    q_shl0   <= std_logic_vector(reg_q(N-2 downto 0) & '0');
    q_shl1   <= std_logic_vector(reg_q(N-2 downto 0) & '1');

    kpk_zero <= (others => '0');
    kpk_prod <= std_logic_vector(reg_q * reg_y);

    -- Sinyal Status
    zero_in  <= '1' when (reg_x = 0 or reg_y = 0 or reg_fpb = 0) else '0';
    cnt_zero <= '1' when (reg_count = 0) else '0';
    ge       <= '1' when (r_next >= ('0' & reg_fpb)) else '0';

    -- Instansiasi Multiplexer Struktural
    U_MUX_X : mux2to1
        generic map (WIDTH => N)
        port map (
            sel => xsel,
            d0  => x_in,
            d1  => x_shl,
            y   => mux_x_out
        );

    U_MUX_CNT : mux2to1
        generic map (WIDTH => N)
        port map (
            sel => cntsel,
            d0  => cnt_init,
            d1  => cnt_dec,
            y   => mux_cnt_out
        );

    U_MUX_R : mux3to1
        generic map (WIDTH => N)
        port map (
            sel => rsel,
            d0  => r_zero,
            d1  => r_pass,
            d2  => r_diff,
            y   => mux_r_out
        );

    U_MUX_Q : mux3to1
        generic map (WIDTH => N)
        port map (
            sel => qsel,
            d0  => q_zero,
            d1  => q_shl0,
            d2  => q_shl1,
            y   => mux_q_out
        );

    U_MUX_KPK : mux2to1
        generic map (WIDTH => 2*N)
        port map (
            sel => kpksel,
            d0  => kpk_zero,
            d1  => kpk_prod,
            y   => mux_kpk_out
        );

    kpk_out <= std_logic_vector(reg_kpk);

    -- Register Datapath
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                reg_x     <= (others => '0');
                reg_y     <= (others => '0');
                reg_fpb   <= (others => '0');
                reg_count <= (others => '0');
                reg_r     <= (others => '0');
                reg_q     <= (others => '0');
                reg_kpk   <= (others => '0');
            else
                if Lx = '1'   then reg_x     <= unsigned(mux_x_out);   end if;
                if Ly = '1'   then reg_y     <= unsigned(y_in);        end if;
                if Lfpb = '1' then reg_fpb   <= unsigned(fpb_in);      end if;
                if Lcnt = '1' then reg_count <= unsigned(mux_cnt_out); end if;
                if Lr = '1'   then reg_r     <= unsigned(mux_r_out);   end if;
                if Lq = '1'   then reg_q     <= unsigned(mux_q_out);   end if;
                if Lkpk = '1' then reg_kpk   <= unsigned(mux_kpk_out); end if;
            end if;
        end if;
    end process;
end architecture structural;
