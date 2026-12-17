# Clock utama 50 MHz (periode 20 ns)
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty

# Input asinkron (disinkronkan 2-FF / debounce di dalam RTL)
set_false_path -from [get_ports {KEY[*]}] -to *
set_false_path -from [get_ports {SW[*]}] -to *
set_false_path -from [get_ports {UART_RXD}] -to *

# Output asinkron ke LED dan jalur serial UART
set_false_path -from * -to [get_ports {LEDG[*]}]
set_false_path -from * -to [get_ports {UART_TXD}]
