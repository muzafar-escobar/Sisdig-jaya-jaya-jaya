library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity datapath_mux is
    port (
        -- select controls from control_unit
        sel_g  : in  std_logic_vector(1 downto 0);
        sel_d  : in  std_logic;
        sel_m  : in  std_logic;

        -- register outputs from datapath_registers
        Reg_A  : in  std_logic_vector(15 downto 0);
        Reg_B  : in  std_logic_vector(15 downto 0);
        Reg_C  : in  std_logic_vector(15 downto 0);
        R_G12  : in  std_logic_vector(15 downto 0);
        R_G2   : in  std_logic_vector(15 downto 0);
        R_Q    : in  std_logic_vector(31 downto 0);
        R_L1   : in  std_logic_vector(31 downto 0);

        -- operands to arithmetic units
        gcd_x  : out std_logic_vector(31 downto 0);
        gcd_y  : out std_logic_vector(31 downto 0);
        div_num: out std_logic_vector(31 downto 0);
        div_den: out std_logic_vector(15 downto 0);
        mul_a  : out std_logic_vector(31 downto 0);
        mul_b  : out std_logic_vector(15 downto 0)
    );
end entity datapath_mux;

architecture rtl of datapath_mux is
begin

    -- GCD operand mux
    gcd_mux : process (sel_g, Reg_A, Reg_B, Reg_C, R_G12, R_L1)
    begin
        gcd_x <= (others => '0');
        gcd_y <= (others => '0');
        case sel_g is
            when "00" =>
                gcd_x <= std_logic_vector(resize(unsigned(Reg_A), 32));
                gcd_y <= std_logic_vector(resize(unsigned(Reg_B), 32));
            when "01" =>
                gcd_x <= std_logic_vector(resize(unsigned(R_G12), 32));
                gcd_y <= std_logic_vector(resize(unsigned(Reg_C), 32));
            when "10" =>
                gcd_x <= R_L1;
                gcd_y <= std_logic_vector(resize(unsigned(Reg_C), 32));
            when others =>
                null;
        end case;
    end process gcd_mux;

    -- Divider operand mux
    div_mux : process (sel_d, Reg_A, R_G12, R_L1, R_G2)
    begin
        div_num <= (others => '0');
        div_den <= (others => '0');
        case sel_d is
            when '0' =>
                div_num <= std_logic_vector(resize(unsigned(Reg_A), 32));
                div_den <= R_G12;
            when '1' =>
                div_num <= R_L1;
                div_den <= R_G2;
            when others =>
                null;
        end case;
    end process div_mux;

    -- Multiplier operand mux
    mul_mux : process (sel_m, R_Q, Reg_B, Reg_C)
    begin
        mul_a <= (others => '0');
        mul_b <= (others => '0');
        case sel_m is
            when '0' =>
                mul_a <= R_Q;
                mul_b <= Reg_B;
            when '1' =>
                mul_a <= R_Q;
                mul_b <= Reg_C;
            when others =>
                null;
        end case;
    end process mul_mux;

end architecture rtl;