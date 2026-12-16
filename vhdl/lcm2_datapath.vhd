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
    component reg_en is
        generic (WIDTH : positive := 16);
        port (
            clk   : in  std_logic;
            reset : in  std_logic;
            en    : in  std_logic;
            d     : in  std_logic_vector(WIDTH-1 downto 0);
            q     : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component sub_n is
        generic (WIDTH : positive := 16);
        port (
            a    : in  std_logic_vector(WIDTH-1 downto 0);
            b    : in  std_logic_vector(WIDTH-1 downto 0);
            diff : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component mul_n is
        generic (WIDTH : positive := 16);
        port (
            a    : in  std_logic_vector(WIDTH-1 downto 0);
            b    : in  std_logic_vector(WIDTH-1 downto 0);
            prod : out std_logic_vector(2*WIDTH-1 downto 0)
        );
    end component;

    component comp_n is
        generic (WIDTH : positive := 16);
        port (
            a  : in  std_logic_vector(WIDTH-1 downto 0);
            b  : in  std_logic_vector(WIDTH-1 downto 0);
            eq : out std_logic;
            gt : out std_logic;
            ge : out std_logic;
            lt : out std_logic
        );
    end component;

    component mux2to1 is
        generic (WIDTH : positive := 16);
        port (
            sel : in  std_logic;
            d0  : in  std_logic_vector(WIDTH-1 downto 0);
            d1  : in  std_logic_vector(WIDTH-1 downto 0);
            y   : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component mux3to1 is
        generic (WIDTH : positive := 16);
        port (
            sel : in  std_logic_vector(1 downto 0);
            d0  : in  std_logic_vector(WIDTH-1 downto 0);
            d1  : in  std_logic_vector(WIDTH-1 downto 0);
            d2  : in  std_logic_vector(WIDTH-1 downto 0);
            y   : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    constant ZERO_N    : std_logic_vector(N-1 downto 0)   := (others => '0');
    constant ZERO_2N   : std_logic_vector(2*N-1 downto 0) := (others => '0');
    constant ONE_N     : std_logic_vector(N-1 downto 0)   := std_logic_vector(to_unsigned(1, N));
    constant INIT_CNT  : std_logic_vector(N-1 downto 0)   := std_logic_vector(to_unsigned(N, N));

    -- Keluaran Register
    signal reg_x, reg_y, reg_fpb : std_logic_vector(N-1 downto 0);
    signal reg_r, reg_q          : std_logic_vector(N-1 downto 0);
    signal reg_count             : std_logic_vector(N-1 downto 0);
    signal reg_kpk               : std_logic_vector(2*N-1 downto 0);

    -- Sinyal Antara
    signal r_next, fpb_ext, r_sub : std_logic_vector(N downto 0);
    signal x_shl, cnt_dec         : std_logic_vector(N-1 downto 0);
    signal q_shl0, q_shl1         : std_logic_vector(N-1 downto 0);
    signal kpk_prod               : std_logic_vector(2*N-1 downto 0);

    signal mux_x_out, mux_cnt_out : std_logic_vector(N-1 downto 0);
    signal mux_r_out, mux_q_out   : std_logic_vector(N-1 downto 0);
    signal mux_kpk_out            : std_logic_vector(2*N-1 downto 0);
    signal x_zero, y_zero, fpb_zero : std_logic;
begin
    -- Pengkabelan Geser-1 & Ekstensi Bit
    r_next  <= reg_r & reg_x(N-1);
    fpb_ext <= '0' & reg_fpb;
    x_shl   <= reg_x(N-2 downto 0) & '0';
    q_shl0  <= reg_q(N-2 downto 0) & '0';
    q_shl1  <= reg_q(N-2 downto 0) & '1';
    zero_in <= x_zero or y_zero or fpb_zero;
    kpk_out <= reg_kpk;

    -- 1. Instansiasi Register Datapath
    U_REG_X : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lx, d => mux_x_out, q => reg_x);

    U_REG_Y : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Ly, d => y_in, q => reg_y);

    U_REG_FPB : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lfpb, d => fpb_in, q => reg_fpb);

    U_REG_CNT : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lcnt, d => mux_cnt_out, q => reg_count);

    U_REG_R : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lr, d => mux_r_out, q => reg_r);

    U_REG_Q : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lq, d => mux_q_out, q => reg_q);

    U_REG_KPK : reg_en
        generic map (WIDTH => 2*N)
        port map (clk => clk, reset => reset, en => Lkpk, d => mux_kpk_out, q => reg_kpk);

    -- 2. Instansiasi Unit Aritmetika (Pengurang & Pengali)
    U_SUB_R : sub_n
        generic map (WIDTH => N+1)
        port map (a => r_next, b => fpb_ext, diff => r_sub);

    U_DEC_CNT : sub_n
        generic map (WIDTH => N)
        port map (a => reg_count, b => ONE_N, diff => cnt_dec);

    U_MUL_KPK : mul_n
        generic map (WIDTH => N)
        port map (a => reg_q, b => reg_y, prod => kpk_prod);

    -- 3. Instansiasi Komparator
    U_CMP_GE : comp_n
        generic map (WIDTH => N+1)
        port map (a => r_next, b => fpb_ext, eq => open, gt => open, ge => ge, lt => open);

    U_CMP_CNT0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_count, b => ZERO_N, eq => cnt_zero, gt => open, ge => open, lt => open);

    U_CMP_X0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_x, b => ZERO_N, eq => x_zero, gt => open, ge => open, lt => open);

    U_CMP_Y0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_y, b => ZERO_N, eq => y_zero, gt => open, ge => open, lt => open);

    U_CMP_FPB0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_fpb, b => ZERO_N, eq => fpb_zero, gt => open, ge => open, lt => open);

    -- 4. Instansiasi Multiplexer
    U_MUX_X : mux2to1
        generic map (WIDTH => N)
        port map (sel => xsel, d0 => x_in, d1 => x_shl, y => mux_x_out);

    U_MUX_CNT : mux2to1
        generic map (WIDTH => N)
        port map (sel => cntsel, d0 => INIT_CNT, d1 => cnt_dec, y => mux_cnt_out);

    U_MUX_R : mux3to1
        generic map (WIDTH => N)
        port map (
            sel => rsel,
            d0  => ZERO_N,
            d1  => r_next(N-1 downto 0),
            d2  => r_sub(N-1 downto 0),
            y   => mux_r_out
        );

    U_MUX_Q : mux3to1
        generic map (WIDTH => N)
        port map (sel => qsel, d0 => ZERO_N, d1 => q_shl0, d2 => q_shl1, y => mux_q_out);

    U_MUX_KPK : mux2to1
        generic map (WIDTH => 2*N)
        port map (sel => kpksel, d0 => ZERO_2N, d1 => kpk_prod, y => mux_kpk_out);
end architecture structural;
