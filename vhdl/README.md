Saat melakukan simulasi untuk menguji fungsionalitas algoritma, Top Entity = fpb_kpk_3bil_top.vhd, tidak perlu melibatkan :
   - uart_tx.vhd
   - uart_rx.vhd
   - btn_debounce.vhd
   - bin_to_bcd.vhd
   - uart_fpb_kpk_ctrl.vhd
   - cyclone2_fpb_kpk_uart_top.vhd

Saat melakukan testing fpga, semua file vhdl harus dilibatkan dan Top Entity = cyclone2_fpb_kpk_uart_top.vhd
