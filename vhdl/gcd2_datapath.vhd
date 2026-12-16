library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gcd2_datapath is
    generic (
        N : positive := 16
    );
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        x_in    : in  std_logic_vector(N-1 downto 0);
        y_in    : in  std_logic_vector(N-1 downto 0);
        -- Sinyal Kontrol
        xsel    : in  std_logic_vector(1 downto 0);
        ysel    : in  std_logic_vector(1 downto 0);
        zsel    : in  std_logic;
        Lx      : in  std_logic;
        Ly      : in  std_logic;
        Lshift  : in  std_logic;
        Lz      : in  std_logic;
        -- Sinyal Status
        zero_in : out std_logic;
        eq      : out std_logic;
        gt      : out std_logic;
        -- Keluaran Data
        z       : out std_logic_vector(N-1 downto 0)
    );
end entity gcd2_datapath;

architecture structural of gcd2_datapath is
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

    component ctz_unit is
        generic (N : positive := 16);
        port (
            data_in : in  std_logic_vector(N-1 downto 0);
            k_out   : out natural range 0 to N
        );
    end component;

    component shifter_right is
        generic (WIDTH : positive := 16);
        port (
            data_in  : in  std_logic_vector(WIDTH-1 downto 0);
            shamt    : in  natural range 0 to WIDTH;
            data_out : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component shifter_left is
        generic (WIDTH : positive := 16);
        port (
            data_in  : in  std_logic_vector(WIDTH-1 downto 0);
            shamt    : in  natural range 0 to WIDTH;
            data_out : out std_logic_vector(WIDTH-1 downto 0)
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

    constant ZERO_VEC : std_logic_vector(N-1 downto 0) := (others => '0');

    -- Keluaran Register
    signal reg_x, reg_y, reg_z : std_logic_vector(N-1 downto 0);
    signal reg_shift_vec       : std_logic_vector(N-1 downto 0);
    signal reg_shift_int       : natural range 0 to N;

    -- Sinyal Antara
    signal or_xy                 : std_logic_vector(N-1 downto 0);
    signal ctz_x, ctz_y, ctz_or  : natural range 0 to N;
    signal ctz_or_vec            : std_logic_vector(N-1 downto 0);
    signal x_shr, x_sub          : std_logic_vector(N-1 downto 0);
    signal y_shr, y_sub          : std_logic_vector(N-1 downto 0);
    signal z_shl                 : std_logic_vector(N-1 downto 0);
    signal mux_x_out, mux_y_out, mux_z_out : std_logic_vector(N-1 downto 0);
    signal x_is_zero, y_is_zero  : std_logic;
begin
    -- Pengkabelan & Gerbang Logika Dasar
    or_xy         <= reg_x or reg_y;
    ctz_or_vec    <= std_logic_vector(to_unsigned(ctz_or, N));
    reg_shift_int <= to_integer(unsigned(reg_shift_vec));
    zero_in       <= x_is_zero or y_is_zero;
    z             <= reg_z;

    -- 1. Instansiasi Register Datapath
    U_REG_X : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lx, d => mux_x_out, q => reg_x);

    U_REG_Y : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Ly, d => mux_y_out, q => reg_y);

    U_REG_SHIFT : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lshift, d => ctz_or_vec, q => reg_shift_vec);

    U_REG_Z : reg_en
        generic map (WIDTH => N)
        port map (clk => clk, reset => reset, en => Lz, d => mux_z_out, q => reg_z);

    -- 2. Instansiasi Unit CTZ
    U_CTZ_X : ctz_unit
        generic map (N => N)
        port map (data_in => reg_x, k_out => ctz_x);

    U_CTZ_Y : ctz_unit
        generic map (N => N)
        port map (data_in => reg_y, k_out => ctz_y);

    U_CTZ_OR : ctz_unit
        generic map (N => N)
        port map (data_in => or_xy, k_out => ctz_or);

    -- 3. Instansiasi Barrel Shifter Kanan & Kiri
    U_SHR_X : shifter_right
        generic map (WIDTH => N)
        port map (data_in => reg_x, shamt => ctz_x, data_out => x_shr);

    U_SHR_Y : shifter_right
        generic map (WIDTH => N)
        port map (data_in => reg_y, shamt => ctz_y, data_out => y_shr);

    U_SHL_Z : shifter_left
        generic map (WIDTH => N)
        port map (data_in => reg_x, shamt => reg_shift_int, data_out => z_shl);

    -- 4. Instansiasi Pengurang
    U_SUB_XY : sub_n
        generic map (WIDTH => N)
        port map (a => reg_x, b => reg_y, diff => x_sub);

    U_SUB_YX : sub_n
        generic map (WIDTH => N)
        port map (a => reg_y, b => reg_x, diff => y_sub);

    -- 5. Instansiasi Komparator
    U_CMP_XY : comp_n
        generic map (WIDTH => N)
        port map (a => reg_x, b => reg_y, eq => eq, gt => gt, ge => open, lt => open);

    U_CMP_X0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_x, b => ZERO_VEC, eq => x_is_zero, gt => open, ge => open, lt => open);

    U_CMP_Y0 : comp_n
        generic map (WIDTH => N)
        port map (a => reg_y, b => ZERO_VEC, eq => y_is_zero, gt => open, ge => open, lt => open);

    -- 6. Instansiasi Multiplexer
    U_MUX_X : mux3to1
        generic map (WIDTH => N)
        port map (sel => xsel, d0 => x_in, d1 => x_shr, d2 => x_sub, y => mux_x_out);

    U_MUX_Y : mux3to1
        generic map (WIDTH => N)
        port map (sel => ysel, d0 => y_in, d1 => y_shr, d2 => y_sub, y => mux_y_out);

    U_MUX_Z : mux2to1
        generic map (WIDTH => N)
        port map (sel => zsel, d0 => or_xy, d1 => z_shl, y => mux_z_out);
end architecture structural;
