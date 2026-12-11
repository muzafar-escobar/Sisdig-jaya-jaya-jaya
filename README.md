# Sisdig-jaya-jaya-jaya

Repositori ini digunakan untuk keperluan Tugas Besar Sistem Digital.

Kelompok : 34
- Muhammad Farras Hanif
- Kiyoshi Reshad Hartanto
- Hideaki Hafizudin Muzafar

- Tahap 1 — Sinyal & Lebar Bit 
Zero_out di luar, zero_flag di dalam, arah indeks downto, Reset active high (Reset = '1'), dan handshake *_start / *_done.
Lebar bit GCD_core dibuat 32 bit, LCM_core dibuat 48 bit 

- Tahap 2 — Komponen Dasar Datapath: zero_detector, Register, Mux

- Tahap 3 — Blok Aritmatika: fast_binary_gcd, divider_u, multiplier_u
Bangun dan uji masing-masing blok aritmatika secara terpisah dengan handshake *_start  *_done.
rshift_k itu masuk ke GCD_core atau enggak ya?

- Tahap 4 — Perangkaian datapath.vhd:
Hubungkan register, mux, detektor nol, dan ketiga unit aritmatika di dalam datapath.vhd. Pada tahap ini pastikan jalur umpan balik (G12, L1, G2, Q) dan lebar bit (15 downto 0, 31 downto 0, 47 downto 0) sudah nyambung tanpa width mismatch.

- Tahap 5 — Pembuatan control_unit.vhd (FSM S0–S9):
Implementasikan FSM yang memantau Start, zero_flag, gcd_done, div_done, dan mul_done, lalu mengeluarkan sinyal kontrol ke datapath serta Busy, Done, dan Zero_out ke luar. Pastikan setiap transisi menunggu sinyal *_done yang sesuai agar tidak melompat state sebelum perhitungan selesai.

Tahap 6 — Integrasi ke gcd_lcm_3_top.vhd (Top-Level) & Verifikasi:
Satukan control_unit dan datapath di top-level entity sesuai tabel I/O. Jalankan simulasi testbench terlebih dahulu untuk memastikan perilaku logika dan waktu done tepat, lalu lanjutkan sintesis dan pin assignment pada FPGA Cyclone II.

