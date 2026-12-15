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

architecture rtl of lcm2_datapath is
    signal reg_x, reg_y, reg_fpb : unsigned(N-1 downto 0);
    signal reg_r, reg_q          : unsigned(N-1 downto 0);
    signal reg_count             : natural range 0 to N;
    signal reg_kpk               : unsigned(2*N-1 downto 0);

    signal mux_x, mux_r, mux_q   : unsigned(N-1 downto 0);
    signal mux_cnt               : natural range 0 to N;
    signal mux_kpk               : unsigned(2*N-1 downto 0);
    signal r_next, r_sub         : unsigned(N downto 0);
begin
    -- Aritmetika Pembagi Restoring
    r_next <= reg_r & reg_x(N-1);
    r_sub  <= r_next - ('0' & reg_fpb);

    -- Sinyal Status
    zero_in  <= '1' when (reg_x = 0 or reg_y = 0 or reg_fpb = 0) else '0';
    cnt_zero <= '1' when (reg_count = 0) else '0';
    ge       <= '1' when (r_next >= ('0' & reg_fpb)) else '0';

    -- Multiplexer
    mux_x <= unsigned(x_in) when xsel = '0' else
             (reg_x(N-2 downto 0) & '0');

    mux_cnt <= N when cntsel = '0' else
               (reg_count - 1) when reg_count > 0 else 0;

    with rsel select
        mux_r <= (others => '0')      when "00",
                 r_next(N-1 downto 0) when "01",
                 r_sub(N-1 downto 0)  when "10",
                 (others => '0')      when others;

    with qsel select
        mux_q <= (others => '0')             when "00",
                 (reg_q(N-2 downto 0) & '0') when "01",
                 (reg_q(N-2 downto 0) & '1') when "10",
                 (others => '0')             when others;

    mux_kpk <= (others => '0') when kpksel = '0' else
               (reg_q * reg_y);

    kpk_out <= std_logic_vector(reg_kpk);

    -- Register Datapath
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                reg_x     <= (others => '0');
                reg_y     <= (others => '0');
                reg_fpb   <= (others => '0');
                reg_count <= 0;
                reg_r     <= (others => '0');
                reg_q     <= (others => '0');
                reg_kpk   <= (others => '0');
            else
                if Lx = '1'   then reg_x     <= mux_x;            end if;
                if Ly = '1'   then reg_y     <= unsigned(y_in);   end if;
                if Lfpb = '1' then reg_fpb   <= unsigned(fpb_in); end if;
                if Lcnt = '1' then reg_count <= mux_cnt;          end if;
                if Lr = '1'   then reg_r     <= mux_r;            end if;
                if Lq = '1'   then reg_q     <= mux_q;            end if;
                if Lkpk = '1' then reg_kpk   <= mux_kpk;          end if;
            end if;
        end if;
    end process;
end architecture rtl;