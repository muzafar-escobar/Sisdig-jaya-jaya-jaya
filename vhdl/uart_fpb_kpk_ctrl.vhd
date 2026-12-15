library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_fpb_kpk_ctrl is
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        -- Antarmuka Periferal Board
        sw_manual    : in  std_logic; -- SW[0]: 0=Auto saat Enter, 1=Tunggu KEY[1]
        sw_hex       : in  std_logic; -- SW[1]: 0=Desimal ASCII, 1=Heksadesimal ASCII
        btn_trigger  : in  std_logic; -- Pulsa dari KEY[1]
        led_busy     : out std_logic;
        led_ready    : out std_logic;
        led_wait_btn : out std_logic;
        -- Antarmuka UART RX & TX
        rx_data      : in  std_logic_vector(7 downto 0);
        rx_valid     : in  std_logic;
        tx_start     : out std_logic;
        tx_data      : out std_logic_vector(7 downto 0);
        tx_busy      : in  std_logic;
        -- Antarmuka Inti FPB & KPK 3 Bilangan (16-bit)
        core_start   : out std_logic;
        core_A       : out std_logic_vector(15 downto 0);
        core_B       : out std_logic_vector(15 downto 0);
        core_C       : out std_logic_vector(15 downto 0);
        core_fpb     : in  std_logic_vector(15 downto 0);
        core_kpk     : in  std_logic_vector(47 downto 0);
        core_done    : in  std_logic
    );
end entity uart_fpb_kpk_ctrl;

architecture rtl of uart_fpb_kpk_ctrl is
    type state_type is (
        ST_IDLE_RX,
        ST_WAIT_BTN,
        ST_RUN_CORE,
        ST_WAIT_CORE_LOW,
        ST_CONV_BCD,
        ST_TX_PREP,
        ST_TX_LAUNCH,
        ST_TX_WAIT
    );
    signal state : state_type := ST_IDLE_RX;

    -- Register Parser Input ASCII
    signal reg_A, reg_B, reg_C : unsigned(15 downto 0) := (others => '0');
    signal acc                 : unsigned(19 downto 0) := (others => '0');
    signal op_idx              : natural range 0 to 2  := 0;
    signal has_digits          : std_logic := '0';
    signal err_flag            : std_logic := '0';

    -- Register Hasil & BCD
    signal fpb_latched         : std_logic_vector(15 downto 0) := (others => '0');
    signal kpk_latched         : std_logic_vector(47 downto 0) := (others => '0');
    signal bcd_start           : std_logic := '0';
    signal bcd_fpb_done        : std_logic;
    signal bcd_kpk_done        : std_logic;
    signal bcd_fpb_vec         : std_logic_vector(19 downto 0);
    signal bcd_kpk_vec         : std_logic_vector(59 downto 0);

    -- Register Formatter TX
    signal tx_step             : natural range 0 to 31 := 0;
    signal dig_idx             : natural range 0 to 15 := 0;
    signal leading_zero        : std_logic := '1';
    signal ready_flag          : std_logic := '0';

    function nibble_to_ascii(nib : std_logic_vector(3 downto 0)) return std_logic_vector is
        variable u : unsigned(3 downto 0) := unsigned(nib);
    begin
        if u < 10 then
            return std_logic_vector(resize(u, 8) + x"30");
        else
            return std_logic_vector(resize(u - 10, 8) + x"41");
        end if;
    end function;
begin
    U_BCD_FPB : entity work.bin_to_bcd
        generic map (BIN_WIDTH => 16, BCD_DIGITS => 5)
        port map (
            clk     => clk,
            reset   => reset,
            start   => bcd_start,
            bin_in  => fpb_latched,
            bcd_out => bcd_fpb_vec,
            done    => bcd_fpb_done
        );

    U_BCD_KPK : entity work.bin_to_bcd
        generic map (BIN_WIDTH => 48, BCD_DIGITS => 15)
        port map (
            clk     => clk,
            reset   => reset,
            start   => bcd_start,
            bin_in  => kpk_latched,
            bcd_out => bcd_kpk_vec,
            done    => bcd_kpk_done
        );

    core_A <= std_logic_vector(reg_A);
    core_B <= std_logic_vector(reg_B);
    core_C <= std_logic_vector(reg_C);

    led_busy     <= '1' when (state = ST_RUN_CORE or state = ST_CONV_BCD) else '0';
    led_ready    <= ready_flag;
    led_wait_btn <= '1' when (state = ST_WAIT_BTN) else '0';

    process(clk)
        variable digit_val : unsigned(3 downto 0);
        variable next_acc  : unsigned(19 downto 0);
        variable cur_nib   : std_logic_vector(3 downto 0);
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state        <= ST_IDLE_RX;
                reg_A        <= (others => '0');
                reg_B        <= (others => '0');
                reg_C        <= (others => '0');
                acc          <= (others => '0');
                op_idx       <= 0;
                has_digits   <= '0';
                err_flag     <= '0';
                fpb_latched  <= (others => '0');
                kpk_latched  <= (others => '0');
                bcd_start    <= '0';
                tx_start     <= '0';
                tx_data      <= (others => '0');
                tx_step      <= 0;
                dig_idx      <= 0;
                leading_zero <= '1';
                core_start   <= '0';
                ready_flag   <= '0';
            else
                tx_start <= '0';

                case state is
                    -- =========================================================
                    -- 1. TERIMA DAN PARSE ANGKA DESIMAL DARI SERIAL MONITOR
                    -- =========================================================
                    when ST_IDLE_RX =>
                        core_start <= '0';
                        bcd_start  <= '0';

                        -- Tekan KEY[1] saat idle untuk hitung & kirim ulang data terakhir
                        if btn_trigger = '1' and has_digits = '0' and op_idx = 0 then
                            ready_flag <= '0';
                            core_start <= '1';
                            state      <= ST_RUN_CORE;

                        elsif rx_valid = '1' then
                            -- Karakter digit '0'..'9' (0x30..0x39)
                            if unsigned(rx_data) >= x"30" and unsigned(rx_data) <= x"39" then
                                digit_val  := unsigned(rx_data(3 downto 0));
                                next_acc   := resize(acc(15 downto 0) * to_unsigned(10, 4), 20) + resize(digit_val, 20);
                                if next_acc > 65535 then
                                    acc <= to_unsigned(65535, 20);
                                else
                                    acc <= next_acc;
                                end if;
                                has_digits <= '1';

                            -- Pemisah operand: spasi (0x20), koma (0x2C), titik koma (0x3B), tab (0x09)
                            elsif rx_data = x"20" or rx_data = x"2C" or rx_data = x"3B" or rx_data = x"09" then
                                if has_digits = '1' then
                                    if op_idx = 0 then
                                        reg_A  <= acc(15 downto 0);
                                        op_idx <= 1;
                                    elsif op_idx = 1 then
                                        reg_B  <= acc(15 downto 0);
                                        op_idx <= 2;
                                    end if;
                                    acc        <= (others => '0');
                                    has_digits <= '0';
                                end if;

                            -- Akhir baris: CR (0x0D) atau LF (0x0A)
                            elsif rx_data = x"0D" or rx_data = x"0A" then
                                if has_digits = '1' and op_idx = 2 then
                                    reg_C      <= acc(15 downto 0);
                                    acc        <= (others => '0');
                                    has_digits <= '0';
                                    op_idx     <= 0;
                                    err_flag   <= '0';
                                    ready_flag <= '0';
                                    if sw_manual = '1' then
                                        state <= ST_WAIT_BTN;
                                    else
                                        core_start <= '1';
                                        state      <= ST_RUN_CORE;
                                    end if;
                                elsif has_digits = '1' or op_idx /= 0 then
                                    -- Jumlah operand kurang dari 3
                                    acc        <= (others => '0');
                                    has_digits <= '0';
                                    op_idx     <= 0;
                                    err_flag   <= '1';
                                    tx_step    <= 20; -- Kirim pesan "ERR\r\n"
                                    state      <= ST_TX_PREP;
                                end if;
                            end if;
                        end if;

                    -- =========================================================
                    -- 2. TUNGGU PUSHBUTTON KEY[1] JIKA SW[0] = '1' (MODE MANUAL)
                    -- =========================================================
                    when ST_WAIT_BTN =>
                        if sw_manual = '0' or btn_trigger = '1' then
                            core_start <= '1';
                            state      <= ST_RUN_CORE;
                        end if;

                    -- =========================================================
                    -- 3. JALANKAN INTI FPB & KPK 3 BILANGAN
                    -- =========================================================
                    when ST_RUN_CORE =>
                        if core_done = '1' then
                            fpb_latched <= core_fpb;
                            kpk_latched <= core_kpk;
                            core_start  <= '0';
                            state       <= ST_WAIT_CORE_LOW;
                        end if;

                    when ST_WAIT_CORE_LOW =>
                        if core_done = '0' then
                            bcd_start <= '1';
                            state     <= ST_CONV_BCD;
                        end if;

                    -- =========================================================
                    -- 4. KONVERSI HASIL KE BCD (DOUBLE DABBLE)
                    -- =========================================================
                    when ST_CONV_BCD =>
                        if bcd_kpk_done = '1' then
                            bcd_start  <= '0';
                            ready_flag <= '1';
                            tx_step    <= 0;
                            state      <= ST_TX_PREP;
                        end if;

                    -- =========================================================
                    -- 5. FORMAT DAN KIRIM OUTPUT KE SERIAL MONITOR
                    -- =========================================================
                    when ST_TX_PREP =>
                        case tx_step is
                            when 0 =>
                                tx_data <= x"46"; -- 'F'
                                tx_step <= 1;
                                state   <= ST_TX_LAUNCH;
                            when 1 =>
                                tx_data <= x"50"; -- 'P'
                                tx_step <= 2;
                                state   <= ST_TX_LAUNCH;
                            when 2 =>
                                tx_data <= x"42"; -- 'B'
                                tx_step <= 3;
                                state   <= ST_TX_LAUNCH;
                            when 3 =>
                                tx_data <= x"3D"; -- '='
                                if sw_hex = '1' then
                                    tx_step <= 4;
                                else
                                    dig_idx      <= 4;
                                    leading_zero <= '1';
                                    tx_step      <= 6;
                                end if;
                                state <= ST_TX_LAUNCH;
                            when 4 =>
                                tx_data <= x"30"; -- '0'
                                tx_step <= 5;
                                state   <= ST_TX_LAUNCH;
                            when 5 =>
                                tx_data <= x"78"; -- 'x'
                                dig_idx <= 3;
                                tx_step <= 6;
                                state   <= ST_TX_LAUNCH;

                            -- Cetak nilai FPB (Hex 4-digit atau Desimal 5-digit)
                            when 6 =>
                                if sw_hex = '1' then
                                    cur_nib := fpb_latched(dig_idx*4 + 3 downto dig_idx*4);
                                    tx_data <= nibble_to_ascii(cur_nib);
                                    if dig_idx = 0 then
                                        tx_step <= 7;
                                    else
                                        dig_idx <= dig_idx - 1;
                                    end if;
                                    state <= ST_TX_LAUNCH;
                                else
                                    cur_nib := bcd_fpb_vec(dig_idx*4 + 3 downto dig_idx*4);
                                    if cur_nib = "0000" and leading_zero = '1' and dig_idx > 0 then
                                        dig_idx <= dig_idx - 1; -- Lewati nol di depan
                                    else
                                        leading_zero <= '0';
                                        tx_data      <= nibble_to_ascii(cur_nib);
                                        if dig_idx = 0 then
                                            tx_step <= 7;
                                        else
                                            dig_idx <= dig_idx - 1;
                                        end if;
                                        state <= ST_TX_LAUNCH;
                                    end if;
                                end if;

                            when 7 =>
                                tx_data <= x"2C"; -- ','
                                tx_step <= 8;
                                state   <= ST_TX_LAUNCH;
                            when 8 =>
                                tx_data <= x"20"; -- ' '
                                tx_step <= 9;
                                state   <= ST_TX_LAUNCH;
                            when 9 =>
                                tx_data <= x"4B"; -- 'K'
                                tx_step <= 10;
                                state   <= ST_TX_LAUNCH;
                            when 10 =>
                                tx_data <= x"50"; -- 'P'
                                tx_step <= 11;
                                state   <= ST_TX_LAUNCH;
                            when 11 =>
                                tx_data <= x"4B"; -- 'K'
                                tx_step <= 12;
                                state   <= ST_TX_LAUNCH;
                            when 12 =>
                                tx_data <= x"3D"; -- '='
                                if sw_hex = '1' then
                                    tx_step <= 13;
                                else
                                    dig_idx      <= 14;
                                    leading_zero <= '1';
                                    tx_step      <= 15;
                                end if;
                                state <= ST_TX_LAUNCH;
                            when 13 =>
                                tx_data <= x"30"; -- '0'
                                tx_step <= 14;
                                state   <= ST_TX_LAUNCH;
                            when 14 =>
                                tx_data <= x"78"; -- 'x'
                                dig_idx <= 11;
                                tx_step <= 15;
                                state   <= ST_TX_LAUNCH;

                            -- Cetak nilai KPK (Hex 12-digit atau Desimal 15-digit)
                            when 15 =>
                                if sw_hex = '1' then
                                    cur_nib := kpk_latched(dig_idx*4 + 3 downto dig_idx*4);
                                    tx_data <= nibble_to_ascii(cur_nib);
                                    if dig_idx = 0 then
                                        tx_step <= 16;
                                    else
                                        dig_idx <= dig_idx - 1;
                                    end if;
                                    state <= ST_TX_LAUNCH;
                                else
                                    cur_nib := bcd_kpk_vec(dig_idx*4 + 3 downto dig_idx*4);
                                    if cur_nib = "0000" and leading_zero = '1' and dig_idx > 0 then
                                        dig_idx <= dig_idx - 1;
                                    else
                                        leading_zero <= '0';
                                        tx_data      <= nibble_to_ascii(cur_nib);
                                        if dig_idx = 0 then
                                            tx_step <= 16;
                                        else
                                            dig_idx <= dig_idx - 1;
                                        end if;
                                        state <= ST_TX_LAUNCH;
                                    end if;
                                end if;

                            when 16 =>
                                tx_data <= x"0D"; -- CR (\r)
                                tx_step <= 17;
                                state   <= ST_TX_LAUNCH;
                            when 17 =>
                                tx_data <= x"0A"; -- LF (\n)
                                tx_step <= 18;
                                state   <= ST_TX_LAUNCH;
                            when 18 =>
                                state <= ST_IDLE_RX;

                            -- Pesan singkat "ERR\r\n" jika jumlah input < 3 bilangan
                            when 20 =>
                                tx_data <= x"45"; -- 'E'
                                tx_step <= 21;
                                state   <= ST_TX_LAUNCH;
                            when 21 =>
                                tx_data <= x"52"; -- 'R'
                                tx_step <= 22;
                                state   <= ST_TX_LAUNCH;
                            when 22 =>
                                tx_data <= x"52"; -- 'R'
                                tx_step <= 16;
                                state   <= ST_TX_LAUNCH;
                            when others =>
                                state <= ST_IDLE_RX;
                        end case;

                    when ST_TX_LAUNCH =>
                        tx_start <= '1';
                        state    <= ST_TX_WAIT;

                    when ST_TX_WAIT =>
                        if tx_busy = '0' then
                            state <= ST_TX_PREP;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
