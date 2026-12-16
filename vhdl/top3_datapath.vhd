library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top3_datapath is
    generic (
        N : positive := 16
    );
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        A_in      : in  std_logic_vector(N-1 downto 0);
        B_in      : in  std_logic_vector(N-1 downto 0);
        C_in      : in  std_logic_vector(N-1 downto 0);
        -- Sinyal Kontrol
        xsel      : in  std_logic_vector(1 downto 0);
        ysel      : in  std_logic;
        La        : in  std_logic;
        Lb        : in  std_logic;
        Lc        : in  std_logic;
        Ll1       : in  std_logic;
        Lg        : in  std_logic;
        Lfpb      : in  std_logic;
        Lkpk      : in  std_logic;
        gcd_start : in  std_logic;
        lcm_start : in  std_logic;
        -- Sinyal Status
        gcd_done  : out std_logic;
        lcm_done  : out std_logic;
        -- Keluaran Data
        fpb_out   : out std_logic_vector(N-1 downto 0);
        kpk_out   : out std_logic_vector(3*N-1 downto 0)
    );
end entity top3_datapath;

architecture structural of top3_datapath is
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

    component gcd2_top is
        generic (N : positive := 16);
        port (
            clk   : in  std_logic;
            reset : in  std_logic;
            start : in  std_logic;
            x_in  : in  std_logic_vector(N-1 downto 0);
            y_in  : in  std_logic_vector(N-1 downto 0);
            z     : out std_logic_vector(N-1 downto 0);
            done  : out std_logic
        );
    end component;

    component lcm2_top is
        generic (N : positive := 16);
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
    end component;

    constant ZERO_N : std_logic_vector(N-1 downto 0) := (others => '0');

    -- Keluaran Register Tingkat Atas
    signal reg_A, reg_B, reg_C : std_logic_vector(N-1 downto 0);
    signal reg_L1, reg_g       : std_logic_vector(2*N-1 downto 0);
    signal reg_fpb_out         : std_logic_vector(N-1 downto 0);
    signal reg_kpk_out         : std_logic_vector(3*N-1 downto 0);

    -- Bus Interkoneksi 2N-bit & 4N-bit
    signal A_ext, B_ext, C_ext : std_logic_vector(2*N-1 downto 0);
    signal op_x, op_y          : std_logic_vector(2*N-1 downto 0);
    signal gcd_z               : std_logic_vector(2*N-1 downto 0);
    signal lcm_z               : std_logic_vector(4*N-1 downto 0);
begin
    -- Zero-Extension & Port Keluaran
    A_ext   <= ZERO_N & reg_A;
    B_ext   <= ZERO_N & reg_B;
    C_ext   <= ZERO_N & reg_C;
    fpb_out <= reg_fpb_out;
    kpk_out <= reg_kpk_out;

    -- 1. Instansiasi Register Input, Intermediate, & Output
    U_REG_A : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => La, d => A_in, q => reg_A);

    U_REG_B : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lb, d => B_in, q => reg_B);

    U_REG_C : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lc, d => C_in, q => reg_C);

    U_REG_L1 : reg_en
        generic map (WIDTH => 2*N)
        port map (clk => clk, reset => reset, en => Ll1, d => lcm_z(2*N-1 downto 0), q => reg_L1);

    U_REG_G : reg_en
        generic map (WIDTH => 2*N)
        port map (clk => clk, reset => reset, en => Lg, d => gcd_z, q => reg_g);

    U_REG_FPB_OUT : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lfpb, d => gcd_z(N-1 downto 0), q => reg_fpb_out);

    U_REG_KPK_OUT : reg_en
        generic map (WIDTH => 3*N)
        port map (clk => clk, reset => reset, en => Lkpk, d => lcm_z(3*N-1 downto 0), q => reg_kpk_out);

    -- 2. Instansiasi Multiplexer Operand
    U_MUX_OPX : mux3to1
        generic map (WIDTH => 2*N)
        port map (sel => xsel, d0 => A_ext, d1 => reg_g, d2 => reg_L1, y => op_x);

    U_MUX_OPY : mux2to1
        generic map (WIDTH => 2*N)
        port map (sel => ysel, d0 => B_ext, d1 => C_ext, y => op_y);

    -- 3. Instansiasi Sub-FSMD Inti 2N-bit
    U_GCD2 : gcd2_top
        generic map (N => 2*N)
        port map (
            clk   => clk,
            reset => reset,
            start => gcd_start,
            x_in  => op_x,
            y_in  => op_y,
            z     => gcd_z,
            done  => gcd_done
        );

    U_LCM2 : lcm2_top
        generic map (N => 2*N)
        port map (
            clk     => clk,
            reset   => reset,
            start   => lcm_start,
            x_in    => op_x,
            y_in    => op_y,
            fpb_in  => reg_g,
            kpk_out => lcm_z,
            done    => lcm_done
        );
end architecture structural;
