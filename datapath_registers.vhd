library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity datapath_registers is
    port (
        Clk        : in  std_logic;
        Reset      : in  std_logic;  -- synchronous, active high

        -- operand inputs
        A          : in  std_logic_vector(15 downto 0);
        B          : in  std_logic_vector(15 downto 0);
        C          : in  std_logic_vector(15 downto 0);

        -- load controls
        load_in    : in  std_logic;
        ld_g12     : in  std_logic;
        ld_gcd     : in  std_logic;
        ld_g2      : in  std_logic;
        ld_q       : in  std_logic;
        ld_l1      : in  std_logic;
        ld_lcm     : in  std_logic;
        clr_out    : in  std_logic;

        -- data from computation units
        gcd_result : in  std_logic_vector(15 downto 0);
        div_result : in  std_logic_vector(31 downto 0);
        mul_result : in  std_logic_vector(47 downto 0);

        -- register outputs
        Reg_A      : out std_logic_vector(15 downto 0);
        Reg_B      : out std_logic_vector(15 downto 0);
        Reg_C      : out std_logic_vector(15 downto 0);
        R_G12      : out std_logic_vector(15 downto 0);
        R_GCD      : out std_logic_vector(15 downto 0);
        R_G2       : out std_logic_vector(15 downto 0);
        R_Q        : out std_logic_vector(31 downto 0);
        R_L1       : out std_logic_vector(31 downto 0);
        R_LCM      : out std_logic_vector(47 downto 0)
    );
end entity datapath_registers;

architecture rtl of datapath_registers is
    signal a_r   : unsigned(15 downto 0) := (others => '0');
    signal b_r   : unsigned(15 downto 0) := (others => '0');
    signal c_r   : unsigned(15 downto 0) := (others => '0');
    signal g12_r : unsigned(15 downto 0) := (others => '0');
    signal gcd_r : unsigned(15 downto 0) := (others => '0');
    signal g2_r  : unsigned(15 downto 0) := (others => '0');
    signal q_r   : unsigned(31 downto 0) := (others => '0');
    signal l1_r  : unsigned(31 downto 0) := (others => '0');
    signal lcm_r : unsigned(47 downto 0) := (others => '0');
begin

    reg_proc : process (Clk)
    begin
        if rising_edge(Clk) then
            if Reset = '1' then
                a_r   <= (others => '0');
                b_r   <= (others => '0');
                c_r   <= (others => '0');
                g12_r <= (others => '0');
                gcd_r <= (others => '0');
                g2_r  <= (others => '0');
                q_r   <= (others => '0');
                l1_r  <= (others => '0');
                lcm_r <= (others => '0');
            else
                -- input registers
                if load_in = '1' then
                    a_r <= unsigned(A);
                    b_r <= unsigned(B);
                    c_r <= unsigned(C);
                end if;

                -- intermediate result registers
                if ld_g12 = '1' then
                    g12_r <= unsigned(gcd_result);
                end if;
                if ld_g2 = '1' then
                    g2_r <= unsigned(gcd_result);
                end if;
                if ld_q = '1' then
                    q_r <= unsigned(div_result);
                end if;
                if ld_l1 = '1' then
                    l1_r <= unsigned(mul_result(31 downto 0));
                end if;

                -- output registers: clr_out has priority over ld_*
                if clr_out = '1' then
                    gcd_r <= (others => '0');
                    lcm_r <= (others => '0');
                else
                    if ld_gcd = '1' then
                        gcd_r <= unsigned(gcd_result);
                    end if;
                    if ld_lcm = '1' then
                        lcm_r <= unsigned(mul_result);
                    end if;
                end if;
            end if;
        end if;
    end process reg_proc;

    Reg_A <= std_logic_vector(a_r);
    Reg_B <= std_logic_vector(b_r);
    Reg_C <= std_logic_vector(c_r);
    R_G12 <= std_logic_vector(g12_r);
    R_GCD <= std_logic_vector(gcd_r);
    R_G2  <= std_logic_vector(g2_r);
    R_Q   <= std_logic_vector(q_r);
    R_L1  <= std_logic_vector(l1_r);
    R_LCM <= std_logic_vector(lcm_r);

end architecture rtl;