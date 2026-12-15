library ieee;
use ieee.std_logic_1164.all;

entity cyclone2_fpb_kpk_uart_top is
    generic (
        CLK_FREQ  : positive := 50_000_000;
        BAUD_RATE : positive := 115_200
    );
    port (
        CLOCK_50 : in  std_logic;
        KEY      : in  std_logic_vector(1 downto 0); -- KEY(0)=Reset, KEY(1)=Trigger
        SW       : in  std_logic_vector(1 downto 0); -- SW(0)=Manual, SW(1)=Hex
        UART_RXD : in  std_logic;
        UART_TXD : out std_logic;
        LEDG     : out std_logic_vector(2 downto 0)
    );
end entity cyclone2_fpb_kpk_uart_top;

architecture structural of cyclone2_fpb_kpk_uart_top is
    signal rst_sync1, rst_sync2 : std_logic := '1';
    signal sys_reset            : std_logic;
    signal btn_trig_pulse       : std_logic;

    signal rx_data              : std_logic_vector(7 downto 0);
    signal rx_valid             : std_logic;
    signal tx_start             : std_logic;
    signal tx_data              : std_logic_vector(7 downto 0);
    signal tx_busy              : std_logic;

    signal core_start           : std_logic;
    signal core_A, core_B, core_C : std_logic_vector(15 downto 0);
    signal core_fpb             : std_logic_vector(15 downto 0);
    signal core_kpk             : std_logic_vector(47 downto 0);
    signal core_done            : std_logic;
begin
    -- Sinkronisasi tombol reset KEY(0) aktif-rendah
    process(CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            rst_sync1 <= not KEY(0);
            rst_sync2 <= rst_sync1;
        end if;
    end process;
    sys_reset <= rst_sync2;

    U_DEB_KEY1 : entity work.btn_debounce
        generic map (DEBOUNCE_CLKS => CLK_FREQ / 50) -- 20 ms
        port map (
            clk       => CLOCK_50,
            reset     => sys_reset,
            btn_n     => KEY(1),
            pulse_out => btn_trig_pulse
        );

    U_UART_RX : entity work.uart_rx
        generic map (CLK_FREQ => CLK_FREQ, BAUD_RATE => BAUD_RATE)
        port map (
            clk      => CLOCK_50,
            reset    => sys_reset,
            rx       => UART_RXD,
            rx_data  => rx_data,
            rx_valid => rx_valid
        );

    U_UART_TX : entity work.uart_tx
        generic map (CLK_FREQ => CLK_FREQ, BAUD_RATE => BAUD_RATE)
        port map (
            clk      => CLOCK_50,
            reset    => sys_reset,
            tx_start => tx_start,
            tx_data  => tx_data,
            tx       => UART_TXD,
            tx_busy  => tx_busy
        );

    U_CTRL : entity work.uart_fpb_kpk_ctrl
        port map (
            clk          => CLOCK_50,
            reset        => sys_reset,
            sw_manual    => SW(0),
            sw_hex       => SW(1),
            btn_trigger  => btn_trig_pulse,
            led_busy     => LEDG(0),
            led_ready    => LEDG(1),
            led_wait_btn => LEDG(2),
            rx_data      => rx_data,
            rx_valid     => rx_valid,
            tx_start     => tx_start,
            tx_data      => tx_data,
            tx_busy      => tx_busy,
            core_start   => core_start,
            core_A       => core_A,
            core_B       => core_B,
            core_C       => core_C,
            core_fpb     => core_fpb,
            core_kpk     => core_kpk,
            core_done    => core_done
        );

    U_CORE : entity work.fpb_kpk_3bil_top
        generic map (N => 16)
        port map (
            clk     => CLOCK_50,
            reset   => sys_reset,
            start   => core_start,
            A_in    => core_A,
            B_in    => core_B,
            C_in    => core_C,
            fpb_out => core_fpb,
            kpk_out => core_kpk,
            done    => core_done
        );
end architecture structural;
