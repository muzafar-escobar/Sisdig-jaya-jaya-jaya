library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_fpb_kpk_ctrl is
    generic (
        RX_FIFO_DEPTH : positive := 64
    );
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
    -- FIFO RX internal (mencegah byte hilang saat perhitungan atau TX)
    type rx_fifo_t is array (0 to RX_FIFO_DEPTH-1) of std_logic_vector(7 downto 0);
    signal rx_fifo  : rx_fifo_t := (others => (others => '0'));
    signal wr_ptr   : natural range 0 to RX_FIFO_DEPTH-1 := 0;
    signal rd_ptr   : natural range 0 to RX_FIFO_DEPTH-1 := 0;
    signal fifo_cnt : natural range 0 to RX_FIFO_DEPTH   := 0;
    signal fifo_ovf : std_logic := '0';
    -- Register Parser Input ASCII
    signal reg_A, reg_B, reg_C : unsigned(15 downto 0) := (others => '0');
    signal tmp_A, tmp_B, tmp_C : unsigned(15 downto 0) := (others => '0');
    signal acc                 : unsigned(19 downto 0) := (others => '0');
    signal op_count            : natural range 0 to 3  := 0;
    signal has_digits          : std_logic := '0';
    signal line_active         : std_logic := '0';
    signal parse_err           : std_logic := '0';
    signal rx_hex_mode         : std_logic := '0';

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
    signal cyc_cnt             : unsigned(15 downto 0) := (others => '0');
    signal cyc_latched         : std_logic_vector(15 downto 0) := (others => '0');
    signal tx_hex_mode         : std_logic := '0';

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

    led_busy     <= '1' when (state = ST_RUN_CORE or state = ST_WAIT_CORE_LOW or state = ST_CONV_BCD) else '0';
    led_ready    <= ready_flag;
    led_wait_btn <= '1' when (state = ST_WAIT_BTN) else '0';

    process(clk)
        variable v_do_pop    : boolean;
        variable v_do_push   : boolean;
        variable v_rx_byte   : std_logic_vector(7 downto 0);
        variable v_hex_mode  : std_logic;
        variable v_is_digit  : boolean;
        variable v_digit_val : unsigned(3 downto 0);
        variable v_next_acc  : unsigned(19 downto 0);
        variable cur_nib     : std_logic_vector(3 downto 0);
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state        <= ST_IDLE_RX;
                wr_ptr       <= 0;
                rd_ptr       <= 0;
                fifo_cnt     <= 0;
                fifo_ovf     <= '0';
                reg_A        <= (others => '0');
                reg_B        <= (others => '0');
                reg_C        <= (others => '0');
                tmp_A        <= (others => '0');
                tmp_B        <= (others => '0');
                tmp_C        <= (others => '0');
                acc          <= (others => '0');
                op_count     <= 0;
                has_digits   <= '0';
                line_active  <= '0';
                parse_err    <= '0';
                rx_hex_mode  <= '0';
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
                cyc_cnt      <= (others => '0');
                cyc_latched  <= (others => '0');
                tx_hex_mode  <= '0';
            else
                tx_start <= '0';
                v_do_pop  := (state = ST_IDLE_RX) and (fifo_cnt > 0);
                v_do_push := (rx_valid = '1') and ((fifo_cnt < RX_FIFO_DEPTH) or v_do_pop);

                if v_do_push then
                    rx_fifo(wr_ptr) <= rx_data;
                    if wr_ptr = RX_FIFO_DEPTH - 1 then
                        wr_ptr <= 0;
                    else
                        wr_ptr <= wr_ptr + 1;
                    end if;
                end if;

                if v_do_pop then
                    if rd_ptr = RX_FIFO_DEPTH - 1 then
                        rd_ptr <= 0;
                    else
                        rd_ptr <= rd_ptr + 1;
                    end if;
                end if;

                if v_do_push and (not v_do_pop) then
                    fifo_cnt <= fifo_cnt + 1;
                elsif (not v_do_push) and v_do_pop then
                    fifo_cnt <= fifo_cnt - 1;
                end if;

                case state is
                    -- =========================================================
                    -- 1. TERIMA DAN PARSE ANGKA DESIMAL DARI SERIAL MONITOR
                    -- =========================================================
                    when ST_IDLE_RX =>
                        core_start <= '0';
                        bcd_start  <= '0';

                        if v_do_pop then
                            v_rx_byte := rx_fifo(rd_ptr);

                            -- Kunci basis input sejak karakter pertama dalam satu baris
                            if line_active = '0' then
                                v_hex_mode := sw_hex;
                            else
                                v_hex_mode := rx_hex_mode;
                            end if;

                            -- Dekode digit sesuai basis aktif
                            v_is_digit  := false;
                            v_digit_val := (others => '0');
                            if unsigned(v_rx_byte) >= x"30" and unsigned(v_rx_byte) <= x"39" then
                                v_is_digit  := true;
                                v_digit_val := unsigned(v_rx_byte(3 downto 0));
                            elsif v_hex_mode = '1' and unsigned(v_rx_byte) >= x"41" and unsigned(v_rx_byte) <= x"46" then
                                v_is_digit  := true;
                                v_digit_val := unsigned(v_rx_byte(3 downto 0)) + to_unsigned(9, 4);
                            elsif v_hex_mode = '1' and unsigned(v_rx_byte) >= x"61" and unsigned(v_rx_byte) <= x"66" then
                                v_is_digit  := true;
                                v_digit_val := unsigned(v_rx_byte(3 downto 0)) + to_unsigned(9, 4);
                            end if;

                            -- Akhir baris: CR (0x0D) atau LF (0x0A)
                            if v_rx_byte = x"0D" or v_rx_byte = x"0A" then
                                acc         <= (others => '0');
                                has_digits  <= '0';
                                op_count    <= 0;
                                parse_err   <= '0';
                                line_active <= '0';
                                fifo_ovf    <= '0';

                                if parse_err = '0' and fifo_ovf = '0' and
                                   ((has_digits = '1' and op_count = 2) or
                                    (has_digits = '0' and op_count = 3)) then
                                    reg_A <= tmp_A;
                                    reg_B <= tmp_B;
                                    if has_digits = '1' then
                                        reg_C <= acc(15 downto 0);
                                    else
                                        reg_C <= tmp_C;
                                    end if;
                                    ready_flag <= '0';
                                    if sw_manual = '1' then
                                        state <= ST_WAIT_BTN;
                                    else
                                        cyc_cnt     <= (others => '0');
                                        tx_hex_mode <= sw_hex;
                                        core_start  <= '1';
                                        state       <= ST_RUN_CORE;
                                    end if;
                                elsif parse_err = '1' or fifo_ovf = '1' or line_active = '1' then
                                    ready_flag <= '0';
                                    tx_step    <= 20; -- Kirim pesan "ERR\r\n"
                                    state      <= ST_TX_PREP;
                                end if;

                            -- Pemisah operand: spasi, koma, titik koma, tab
                            elsif v_rx_byte = x"20" or v_rx_byte = x"2C" or v_rx_byte = x"3B" or v_rx_byte = x"09" then
                                if has_digits = '1' then
                                    if op_count = 0 then
                                        tmp_A    <= acc(15 downto 0);
                                        op_count <= 1;
                                    elsif op_count = 1 then
                                        tmp_B    <= acc(15 downto 0);
                                        op_count <= 2;
                                    elsif op_count = 2 then
                                        tmp_C    <= acc(15 downto 0);
                                        op_count <= 3;
                                    else
                                        parse_err <= '1';
                                    end if;
                                    acc        <= (others => '0');
                                    has_digits <= '0';
                                end if;

                            -- Karakter digit valid
                            elsif v_is_digit then
                                if line_active = '0' then
                                    rx_hex_mode <= v_hex_mode;
                                    line_active <= '1';
                                end if;
                                if op_count = 3 then
                                    parse_err <= '1'; -- Operand ke-4 ditolak
                                elsif parse_err = '0' then
                                    if v_hex_mode = '1' then
                                        v_next_acc := acc(15 downto 0) & v_digit_val;
                                    else
                                        v_next_acc := (acc(15 downto 0) * to_unsigned(10, 4)) + resize(v_digit_val, 20);
                                    end if;
                                    if v_next_acc > 65535 then
                                        parse_err <= '1'; -- Overflow > 16-bit ditolak
                                    else
                                        acc <= v_next_acc;
                                    end if;
                                end if;
                                has_digits <= '1';

                            -- Karakter ilegal (huruf di luar basis, minus, Backspace, dll.)
                            else
                                if line_active = '0' then
                                    rx_hex_mode <= v_hex_mode;
                                    line_active <= '1';
                                end if;
                                parse_err <= '1';
                            end if;

                        -- Tekan KEY[1] saat idle (FIFO kosong) untuk hitung ulang data valid terakhir
                        elsif btn_trigger = '1' and has_digits = '0' and op_count = 0 and parse_err = '0' and line_active = '0' then
                            ready_flag  <= '0';
                            cyc_cnt    <= (others => '0');
                            tx_hex_mode <= sw_hex;
                            core_start  <= '1';
                            state       <= ST_RUN_CORE;
                        end if;

                    -- =========================================================
                    -- 2. TUNGGU PUSHBUTTON KEY[1] JIKA SW[0] = '1' (MODE MANUAL)
                    -- =========================================================
                    when ST_WAIT_BTN =>
                        if sw_manual = '0' or btn_trigger = '1' then
                            cyc_cnt     <= (others => '0');
                            tx_hex_mode <= sw_hex;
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
                            cyc_latched <= std_logic_vector(cyc_cnt);
                            core_start  <= '0';
                            state       <= ST_WAIT_CORE_LOW;
                        else
                            cyc_cnt <= cyc_cnt + 1;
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
                        if bcd_fpb_done = '1' and bcd_kpk_done = '1' then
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
                                if tx_hex_mode = '1' then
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
                                if tx_hex_mode = '1' then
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
                                if tx_hex_mode = '1' then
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
                            -- Cetak nilai KPK (Hex 12-digit atau Desimal 15-digit)
                            when 15 =>
                                if tx_hex_mode = '1' then
                                    cur_nib := kpk_latched(dig_idx*4 + 3 downto dig_idx*4);
                                    tx_data <= nibble_to_ascii(cur_nib);
                                    if dig_idx = 0 then
                                        tx_step <= 23;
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
                                            tx_step <= 23;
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
                            -- Cetak ", CYC=0xXXXX" sebelum CR/LF
                            when 23 =>
                                tx_data <= x"2C"; -- ','
                                tx_step <= 24;
                                state   <= ST_TX_LAUNCH;
                            when 24 =>
                                tx_data <= x"20"; -- ' '
                                tx_step <= 25;
                                state   <= ST_TX_LAUNCH;
                            when 25 =>
                                tx_data <= x"43"; -- 'C'
                                tx_step <= 26;
                                state   <= ST_TX_LAUNCH;
                            when 26 =>
                                tx_data <= x"59"; -- 'Y'
                                tx_step <= 27;
                                state   <= ST_TX_LAUNCH;
                            when 27 =>
                                tx_data <= x"43"; -- 'C'
                                tx_step <= 28;
                                state   <= ST_TX_LAUNCH;
                            when 28 =>
                                tx_data <= x"3D"; -- '='
                                tx_step <= 29;
                                state   <= ST_TX_LAUNCH;
                            when 29 =>
                                tx_data <= x"30"; -- '0'
                                tx_step <= 30;
                                state   <= ST_TX_LAUNCH;
                            when 30 =>
                                tx_data <= x"78"; -- 'x'
                                dig_idx <= 3;
                                tx_step <= 31;
                                state   <= ST_TX_LAUNCH;
                            when 31 =>
                                cur_nib := cyc_latched(dig_idx*4 + 3 downto dig_idx*4);
                                tx_data <= nibble_to_ascii(cur_nib);
                                if dig_idx = 0 then
                                    tx_step <= 16; -- Lanjut ke CR/LF
                                else
                                    dig_idx <= dig_idx - 1;
                                end if;
                                state <= ST_TX_LAUNCH;
                            when others =>
                                state <= ST_IDLE_RX;
                        end case;

                    when ST_TX_LAUNCH =>
                        if tx_busy = '1' then
                            tx_start <= '0';
                            state    <= ST_TX_WAIT;
                        else
                            tx_start <= '1';
                        end if;

                    when ST_TX_WAIT =>
                        if tx_busy = '0' then
                            state <= ST_TX_PREP;
                        end if;
                end case;
                if rx_valid = '1' and (not v_do_push) then
                    fifo_ovf <= '1';
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
