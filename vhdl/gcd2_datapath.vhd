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

architecture rtl of gcd2_datapath is
    signal reg_x, reg_y, reg_z : unsigned(N-1 downto 0);
    signal reg_shift           : natural range 0 to N;
    signal mux_x, mux_y, mux_z : unsigned(N-1 downto 0);
    signal ctz_x, ctz_y, ctz_or : natural range 0 to N;
    signal or_xy               : unsigned(N-1 downto 0);
begin
    or_xy <= reg_x or reg_y;

    -- Instansiasi 3 blok CTZ
    U_CTZ_X : entity work.ctz_unit
        generic map (N => N)
        port map (data_in => std_logic_vector(reg_x), k_out => ctz_x);

    U_CTZ_Y : entity work.ctz_unit
        generic map (N => N)
        port map (data_in => std_logic_vector(reg_y), k_out => ctz_y);

    U_CTZ_OR : entity work.ctz_unit
        generic map (N => N)
        port map (data_in => std_logic_vector(or_xy), k_out => ctz_or);

    -- Komparator & Deteksi Zero
    zero_in <= '1' when (reg_x = 0 or reg_y = 0) else '0';
    eq      <= '1' when (reg_x = reg_y) else '0';
    gt      <= '1' when (reg_x > reg_y) else '0';

    -- Multiplexer
    with xsel select
        mux_x <= unsigned(x_in)            when "00",
                 shift_right(reg_x, ctz_x) when "01",
                 (reg_x - reg_y)           when "10",
                 (others => '0')           when others;

    with ysel select
        mux_y <= unsigned(y_in)            when "00",
                 shift_right(reg_y, ctz_y) when "01",
                 (reg_y - reg_x)           when "10",
                 (others => '0')           when others;

    mux_z <= or_xy when zsel = '0' else
             shift_left(reg_x, reg_shift);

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
                if Lx = '1'     then reg_x     <= mux_x;  end if;
                if Ly = '1'     then reg_y     <= mux_y;  end if;
                if Lshift = '1' then reg_shift <= ctz_or; end if;
                if Lz = '1'     then reg_z     <= mux_z;  end if;
            end if;
        end if;
    end process;
end architecture rtl;