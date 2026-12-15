library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_fpb_kpk_3bil_comprehensive is
end entity tb_fpb_kpk_3bil_comprehensive;

architecture sim of tb_fpb_kpk_3bil_comprehensive is
    constant N       : positive := 16;
    constant CLK_PER : time     := 20 ns;

    signal clk      : std_logic := '0';
    signal reset    : std_logic := '1';
    signal start    : std_logic := '0';
    signal A_in     : std_logic_vector(N-1 downto 0)   := (others => '0');
    signal B_in     : std_logic_vector(N-1 downto 0)   := (others => '0');
    signal C_in     : std_logic_vector(N-1 downto 0)   := (others => '0');
    signal fpb_out  : std_logic_vector(N-1 downto 0);
    signal kpk_out  : std_logic_vector(3*N-1 downto 0);
    signal done     : std_logic;
    signal sim_done : boolean := false;

    -- Golden model 64-bit untuk menghindari overflow pada perhitungan KPK 48-bit
    function golden_gcd64(a, b : unsigned(63 downto 0)) return unsigned is
        variable x : unsigned(63 downto 0) := a;
        variable y : unsigned(63 downto 0) := b;
        variable r : unsigned(63 downto 0);
    begin
        while y /= 0 loop
            r := x mod y;
            x := y;
            y := r;
        end loop;
        return x;
    end function;

    function golden_lcm64(a, b : unsigned(63 downto 0)) return unsigned is
        variable g    : unsigned(63 downto 0);
        variable q    : unsigned(63 downto 0);
        variable prod : unsigned(127 downto 0);
    begin
        if a = 0 or b = 0 then
            return to_unsigned(0, 64);
        end if;
        g    := golden_gcd64(a, b);
        q    := a / g;
        prod := q * b;
        return prod(63 downto 0);
    end function;

    -- Konversi vektor biner ke string heksadesimal (portabel VHDL-93/2008)
    function vec_to_hex(slv : std_logic_vector) return string is
        constant HEX_CHARS : string(1 to 16) := "0123456789ABCDEF";
        constant N_NIBBLES : natural := slv'length / 4;
        variable res       : string(1 to N_NIBBLES);
        variable nibble    : unsigned(3 downto 0);
        variable norm      : std_logic_vector(slv'length-1 downto 0) := slv;
    begin
        for i in 0 to N_NIBBLES-1 loop
            nibble := unsigned(norm(slv'length - 1 - i*4 downto slv'length - 4 - i*4));
            res(i + 1) := HEX_CHARS(to_integer(nibble) + 1);
        end loop;
        return res;
    end function;

    -- Format tampilan KPK 48-bit (heksadesimal + desimal jika muat dalam 31-bit)
    function u48_to_str(val : unsigned(47 downto 0)) return string is
    begin
        if val(47 downto 31) = 0 then
            return "0x" & vec_to_hex(std_logic_vector(val)) &
                   " (" & integer'image(to_integer(val(30 downto 0))) & ")";
        else
            return "0x" & vec_to_hex(std_logic_vector(val));
        end if;
    end function;
begin
    clk <= not clk after CLK_PER / 2 when not sim_done else '0';

    DUT : entity work.fpb_kpk_3bil_top
        generic map (N => N)
        port map (
            clk     => clk,
            reset   => reset,
            start   => start,
            A_in    => A_in,
            B_in    => B_in,
            C_in    => C_in,
            fpb_out => fpb_out,
            kpk_out => kpk_out,
            done    => done
        );

    process
        variable pass_cnt : natural := 0;
        variable min_cyc  : natural := 999999;
        variable max_cyc  : natural := 0;
        variable sum_cyc  : natural := 0;

        procedure run_case(
            val_a     : in natural;
            val_b     : in natural;
            val_c     : in natural;
            label_str : in string
        ) is
            variable a64, b64, c64 : unsigned(63 downto 0);
            variable exp_fpb64     : unsigned(63 downto 0);
            variable exp_kpk64     : unsigned(63 downto 0);
            variable cycles        : natural := 0;
        begin
            a64       := to_unsigned(val_a, 64);
            b64       := to_unsigned(val_b, 64);
            c64       := to_unsigned(val_c, 64);
            exp_fpb64 := golden_gcd64(golden_gcd64(a64, b64), c64);
            exp_kpk64 := golden_lcm64(golden_lcm64(a64, b64), c64);

            -- Terapkan stimulus 1 ns setelah rising edge untuk mencegah race kondisi delta-cycle
            wait until rising_edge(clk);
            wait for 1 ns;
            A_in  <= std_logic_vector(to_unsigned(val_a, N));
            B_in  <= std_logic_vector(to_unsigned(val_b, N));
            C_in  <= std_logic_vector(to_unsigned(val_c, N));
            start <= '1';

            loop
                wait until rising_edge(clk);
                cycles := cycles + 1;
                wait for 1 ns;
                exit when done = '1';
                assert cycles < 2500
                    report "TIMEOUT pada kasus: " & label_str severity failure;
            end loop;

            assert unsigned(fpb_out) = exp_fpb64(N-1 downto 0)
                report "FAIL FPB [" & label_str & "] (" &
                       integer'image(val_a) & "," & integer'image(val_b) & "," & integer'image(val_c) &
                       ") | diharapkan=" & integer'image(to_integer(exp_fpb64(N-1 downto 0))) &
                       " aktual=" & integer'image(to_integer(unsigned(fpb_out)))
                severity failure;

            assert unsigned(kpk_out) = exp_kpk64(3*N-1 downto 0)
                report "FAIL KPK [" & label_str & "] (" &
                       integer'image(val_a) & "," & integer'image(val_b) & "," & integer'image(val_c) &
                       ") | diharapkan=" & u48_to_str(exp_kpk64(3*N-1 downto 0)) &
                       " aktual=" & u48_to_str(unsigned(kpk_out))
                severity failure;

            pass_cnt := pass_cnt + 1;
            if cycles < min_cyc then min_cyc := cycles; end if;
            if cycles > max_cyc then max_cyc := cycles; end if;
            sum_cyc := sum_cyc + cycles;

            report "OK [" & label_str & "] (" &
                   integer'image(val_a) & "," & integer'image(val_b) & "," & integer'image(val_c) &
                   ") -> FPB=" & integer'image(to_integer(unsigned(fpb_out))) &
                   ", KPK=" & u48_to_str(unsigned(kpk_out)) &
                   " [" & integer'image(cycles) & " siklus]"
                severity note;

            -- Kembalikan start ke '0' dan tunggu FSM kembali ke S0 (done = '0')
            start <= '0';
            loop
                wait until rising_edge(clk);
                wait for 1 ns;
                exit when done = '0';
            end loop;
        end procedure;
    begin
        -- Inisialisasi reset sinkron
        reset <= '1';
        start <= '0';
        wait for 3 * CLK_PER;
        wait until rising_edge(clk);
        wait for 1 ns;
        reset <= '0';

        -- =====================================================================
        -- KATEGORI 1: Kasus Nol (Zero Edge Cases)
        -- =====================================================================
        run_case(0,     0,     0,     "01. Semua input nol");
        run_case(0,     0,     1,     "02. Dua nol dan satuan");
        run_case(0,     0,     65535, "03. Dua nol dan maksimum 16-bit");
        run_case(0,     48,    72,    "04. Hanya A nol");
        run_case(48,    0,     72,    "05. Hanya B nol");
        run_case(48,    72,    0,     "06. Hanya C nol");

        -- =====================================================================
        -- KATEGORI 2: Elemen Identitas & Nilai Satuan
        -- =====================================================================
        run_case(1,     1,     1,     "07. Semua satuan");
        run_case(1,     1,     65535, "08. Dua satuan dan maksimum");
        run_case(1,     360,   480,   "09. A=1 sementara FPB(B,C)=120");
        run_case(360,   480,   1,     "10. C=1 sementara FPB(A,B)=120");

        -- =====================================================================
        -- KATEGORI 3: Bilangan Identik
        -- =====================================================================
        run_case(42,    42,    42,    "11. Identik kecil (42)");
        run_case(32768, 32768, 32768, "12. Identik pangkat dua (2^15)");
        run_case(65535, 65535, 65535, "13. Identik maksimum (2^16 - 1)");

        -- =====================================================================
        -- KATEGORI 4: Pangkat Dua & Faktor Biner (Stress Barrel Shifter CTZ)
        -- =====================================================================
        run_case(2,     4,     8,     "14. Pangkat dua kecil (2,4,8)");
        run_case(32768, 16384, 8192,  "15. Pangkat dua tinggi (2^15,2^14,2^13)");
        run_case(32768, 1,     2,     "16. Kontras CTZ ekstrem (k=15 vs k=0)");
        run_case(49152, 24576, 12288, "17. Kelipatan ganjil x pangkat dua");

        -- =====================================================================
        -- KATEGORI 5: Kelipatan Berantai (Divisibility Chains)
        -- =====================================================================
        run_case(15,    45,    90,    "18. Kelipatan naik A|B|C");
        run_case(90,    45,    15,    "19. Kelipatan turun C|B|A");
        run_case(17,    170,   1700,  "20. Kelipatan desimal (17,170,1700)");

        -- =====================================================================
        -- KATEGORI 6: Koprima Berpasangan (Batas Atas KPK 48-bit)
        -- =====================================================================
        run_case(2,     3,     5,     "21. Tiga prima terkecil");
        run_case(97,    101,   103,   "22. Tiga prima menengah");
        run_case(65535, 65534, 65533, "23. Tiga bilangan terbesar berurutan (48-bit)");
        run_case(65521, 65519, 65497, "24. Tiga bilangan prima 16-bit terbesar");

        -- =====================================================================
        -- KATEGORI 7: Koprima Global, Namun Berpasangan Tidak Koprima
        -- =====================================================================
        run_case(6,     10,    15,    "25. Koprima global (6,10,15)");
        run_case(15,    21,    35,    "26. Koprima global (15,21,35)");
        run_case(3570,  5610,  6630,  "27. Faktor persekutuan berpasangan besar");

        -- =====================================================================
        -- KATEGORI 8: Deret Fibonacci Berurutan (Iterasi Euclidean Terpanjang)
        -- =====================================================================
        run_case(233,   377,   610,   "28. Fibonacci (F13, F14, F15)");
        run_case(17711, 28657, 46368, "29. Fibonacci maksimum 16-bit (F22,F23,F24)");

        -- =====================================================================
        -- KATEGORI 9: Bilangan Komposit Tinggi (Highly Composite)
        -- =====================================================================
        run_case(55440, 27720, 41580, "30. Komposit tinggi 1");
        run_case(60480, 50400, 45360, "31. Komposit tinggi 2");

        -- =====================================================================
        -- KATEGORI 10: Invariansi Permutasi (Sifat Komutatif)
        -- =====================================================================
        run_case(2520,  3960,  4620,  "32. Permutasi I   (2520,3960,4620)");
        run_case(4620,  2520,  3960,  "33. Permutasi II  (4620,2520,3960)");
        run_case(3960,  4620,  2520,  "34. Permutasi III (3960,4620,2520)");
        run_case(65535, 255,   17,    "35. Faktor Fermat menurun (65535,255,17)");
        run_case(17,    255,   65535, "36. Faktor Fermat menaik  (17,255,65535)");

        report "======================================================================" severity note;
        report "PASS [tb_fpb_kpk_3bil_comprehensive]: " & integer'image(pass_cnt) &
               " dari 36 kasus uji berhasil | Latensi min=" & integer'image(min_cyc) &
               ", rata-rata=" & integer'image(sum_cyc / pass_cnt) &
               ", maks=" & integer'image(max_cyc) & " siklus."
            severity note;
        report "======================================================================" severity note;

        sim_done <= true;
        wait;
    end process;
end architecture sim;