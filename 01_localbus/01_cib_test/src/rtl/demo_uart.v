module demo_uart(
    input sys_clk,
    input rst_n,
    
    input uart_rx,
    output reg uart_tx
    
   );

assign uart_tx = uart_rx;





endmodule