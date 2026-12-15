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
    component ctz_unit is
        generic (
            N : positive := 16
        );
        port (
            data_in : in  std_logic_vector(N-1 downto 0);
            k_out   : out natural range 0 to N
        );
    end component;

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
    signal reg_x, reg_y, reg_z : unsigned(N-1 downto 0);
    signal reg_shift           : natural range 0 to N;

    -- Sinyal Antara Blok Aritmetika
    signal ctz_x, ctz_y, ctz_or : natural range 0 to N;
    signal or_xy                : unsigned(N-1 downto 0);

    -- Sinyal Kabel ke Port Mux
    signal x_shr, x_sub         : std_logic_vector(N-1 downto 0);
    signal y_shr, y_sub         : std_logic_vector(N-1 downto 0);
    signal z_or_vec, z_shl      : std_logic_vector(N-1 downto 0);
    signal mux_x_out, mux_y_out, mux_z_out : std_logic_vector(N-1 downto 0);
begin
    -- Blok Aritmetika & Logika Kombinasional
    or_xy    <= reg_x or reg_y;
    x_shr    <= std_logic_vector(shift_right(reg_x, ctz_x));
    x_sub    <= std_logic_vector(reg_x - reg_y);
    y_shr    <= std_logic_vector(shift_right(reg_y, ctz_y));
    y_sub    <= std_logic_vector(reg_y - reg_x);
    z_or_vec <= std_logic_vector(or_xy);
    z_shl    <= std_logic_vector(shift_left(reg_x, reg_shift));

    -- Komparator & Deteksi Zero
    zero_in <= '1' when (reg_x = 0 or reg_y = 0) else '0';
    eq      <= '1' when (reg_x = reg_y) else '0';
    gt      <= '1' when (reg_x > reg_y) else '0';

    -- Instansiasi Unit CTZ
    U_CTZ_X : ctz_unit
        generic map (N => N)
        port map (data_in => std_logic_vector(reg_x), k_out => ctz_x);

    U_CTZ_Y : ctz_unit
        generic map (N => N)
        port map (data_in => std_logic_vector(reg_y), k_out => ctz_y);

    U_CTZ_OR : ctz_unit
        generic map (N => N)
        port map (data_in => z_or_vec, k_out => ctz_or);

    -- Instansiasi Multiplexer Struktural
    U_MUX_X : mux3to1
        generic map (WIDTH => N)
        port map (
            sel => xsel,
            d0  => x_in,
            d1  => x_shr,
            d2  => x_sub,
            y   => mux_x_out
        );

    U_MUX_Y : mux3to1
        generic map (WIDTH => N)
        port map (
            sel => ysel,
            d0  => y_in,
            d1  => y_shr,
            d2  => y_sub,
            y   => mux_y_out
        );

    U_MUX_Z : mux2to1
        generic map (WIDTH => N)
        port map (
            sel => zsel,
            d0  => z_or_vec,
            d1  => z_shl,
            y   => mux_z_out
        );

    z <= std_logic_vector(reg_z);

    -- Register Datapath
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                reg_x     <= (others => '0');
                reg_y     <= (others => '0');
                reg_shift <= 0;
                reg_z     <= (others => '0');
            else
                if Lx = '1'     then reg_x     <= unsigned(mux_x_out); end if;
                if Ly = '1'     then reg_y     <= unsigned(mux_y_out); end if;
                if Lshift = '1' then reg_shift <= ctz_or;              end if;
                if Lz = '1'     then reg_z     <= unsigned(mux_z_out); end if;
            end if;
        end if;
    end process;
end architecture structural;
