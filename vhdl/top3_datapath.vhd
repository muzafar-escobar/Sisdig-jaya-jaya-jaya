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

architecture rtl of top3_datapath is
    signal reg_A, reg_B, reg_C : std_logic_vector(N-1 downto 0);
    signal reg_L1, reg_g       : std_logic_vector(2*N-1 downto 0);
    signal reg_fpb_out         : std_logic_vector(N-1 downto 0);
    signal reg_kpk_out         : std_logic_vector(3*N-1 downto 0);

    signal A_ext, B_ext, C_ext : std_logic_vector(2*N-1 downto 0);
    signal op_x, op_y          : std_logic_vector(2*N-1 downto 0);
    signal gcd_z               : std_logic_vector(2*N-1 downto 0);
    signal lcm_z               : std_logic_vector(4*N-1 downto 0);
begin
    A_ext <= std_logic_vector(to_unsigned(0, N)) & reg_A;
    B_ext <= std_logic_vector(to_unsigned(0, N)) & reg_B;
    C_ext <= std_logic_vector(to_unsigned(0, N)) & reg_C;

    with xsel select
        op_x <= A_ext           when "00",
                reg_g           when "01",
                reg_L1          when "10",
                (others => '0') when others;

    op_y <= B_ext when ysel = '0' else C_ext;

    -- Instansiasi Sub-Modul Inti 2N-bit
    U_GCD2 : entity work.gcd2_top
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

    U_LCM2 : entity work.lcm2_top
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

    fpb_out <= reg_fpb_out;
    kpk_out <= reg_kpk_out;

    -- Register Datapath Tingkat Atas
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                reg_A       <= (others => '0');
                reg_B       <= (others => '0');
                reg_C       <= (others => '0');
                reg_L1      <= (others => '0');
                reg_g       <= (others => '0');
                reg_fpb_out <= (others => '0');
                reg_kpk_out <= (others => '0');
            else
                if La = '1'   then reg_A       <= A_in;                  end if;
                if Lb = '1'   then reg_B       <= B_in;                  end if;
                if Lc = '1'   then reg_C       <= C_in;                  end if;
                if Ll1 = '1'  then reg_L1      <= lcm_z(2*N-1 downto 0); end if;
                if Lg = '1'   then reg_g       <= gcd_z;                 end if;
                if Lfpb = '1' then reg_fpb_out <= gcd_z(N-1 downto 0);   end if;
                if Lkpk = '1' then reg_kpk_out <= lcm_z(3*N-1 downto 0); end if;
            end if;
        end if;
    end process;
end architecture rtl;