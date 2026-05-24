module cib_uart_localbus (
    input sys_clk,
    input rst_n,
    
    input uart_rx,
    output uart_tx,

    output testpin,
    output testpin1,
    output testpin2,
    output testpin3

);


    
reg [15:0] rx_cmd[0:2];
reg [2:0] rx_cmd_cnt;


reg [7:0] rx_data[0:4];
reg [2:0] rx_data_cnt;

wire [7:0] rx_data_buff;
wire rx_data_valid;
wire tx_done;

uart_slave u_uart_slave (
   .sys_clk(sys_clk),
   .rst_n(rst_n),
   .uart_rx(uart_rx),
   .rx_data(rx_data_buff),
   .rx_data_valid(rx_data_valid)
   //.testpin(testpin1)
);




uart_master u_uart_master (
   .sys_clk(sys_clk),
   .rst_n(rst_n),
   .tx_data(tx_data_buff),
   .tx_flag(tx_flag),
   .tx_done(tx_done),
   .uart_tx(uart_tx)
);


assign testpin = tx_done;
assign testpin1 = cmd_valid_flag;
assign testpin2 = tx_flag;
assign testpin3 = cmd_txdata_done;

// 接受命令解析状态机
localparam CMD_IDLE = 3'h0;
localparam CMD_START = 3'h1;
localparam CMD_DATA = 3'h2;
localparam CMD_STOP = 3'h3;
localparam CMD_DONE = 3'h4;
reg [2:0] cur_cmd_fsm;
reg cmd_valid_flag;
//test

always @(posedge sys_clk or negedge rst_n) begin
   if (!rst_n) begin
      cur_cmd_fsm <= CMD_IDLE;
      rx_data_cnt <= 3'h0;
      cmd_valid_flag <= 1'b0;
   end
   else begin
      case(cur_cmd_fsm)
         CMD_IDLE: begin
            if(rx_data_valid) begin
               if(rx_data_buff == 8'h03) begin
                  cur_cmd_fsm <= CMD_START;
               end
               else begin
                  cur_cmd_fsm <= CMD_IDLE;
               end
            end
         end
         CMD_START: begin
            if(rx_data_valid) begin
               rx_data[rx_data_cnt] <= rx_data_buff;
               rx_data_cnt <= rx_data_cnt + 1;
               if(rx_data_cnt == 3'h4) begin
                  cur_cmd_fsm <= CMD_DATA;
                  rx_data_cnt <= 3'h0;
               end
            end
         end
         CMD_DATA: begin
            if(rx_data[4] == 8'h0D) begin
               rx_cmd[0] <= {rx_data[0], rx_data[1]};
               rx_cmd[1] <= {rx_data[2], rx_data[3]};
               cur_cmd_fsm <= CMD_STOP;
            end
            else begin
               cur_cmd_fsm <= CMD_IDLE;
            end
         end
         CMD_STOP: begin
            cmd_valid_flag <= 1'b1;
            cur_cmd_fsm <= CMD_DONE;
         end
         CMD_DONE: begin
            cmd_valid_flag <= 1'b0;
            cur_cmd_fsm <= CMD_IDLE;
         end
      endcase
   end
end









reg tx_flag;
reg [7:0] tx_data_buff;
reg [2:0] cur_txdata_fsm;
reg cmd_txdata_done;

localparam TXDATA_IDLE = 3'h0;
localparam TXDATA_SENDL = 3'h1;
localparam TXDATA_SENDH = 3'h2;
localparam TXDATA_STOP = 3'h3;
localparam TXDATA_DONE = 3'h4;

always @(posedge sys_clk or negedge rst_n) begin
   if (!rst_n) begin
      cur_txdata_fsm <= TXDATA_IDLE;
      cmd_txdata_done <= 1'b0;
      tx_flag <= 1'b0;
      tx_data_buff <= 8'hff;
   end
   else begin
      case(cur_txdata_fsm)
      TXDATA_IDLE: begin
         tx_data_buff <= 8'hff;
         cmd_txdata_done <= 1'b0;
         if(cmd_valid_flag) begin
            cur_txdata_fsm <= TXDATA_SENDL;
         end
      end
      TXDATA_SENDL: begin
         tx_data_buff <= rx_cmd[0][7:0];
         tx_flag <= 1'b1;
         cur_txdata_fsm <= TXDATA_SENDH;
      end
      TXDATA_SENDH: begin
         tx_flag <= 1'b0;
         if(tx_done) begin
            tx_data_buff <= rx_cmd[0][15:8];
            cur_txdata_fsm <= TXDATA_STOP;
            tx_flag <= 1'b1;
         end
      end
      TXDATA_STOP: begin
         tx_flag <= 1'b0;
         if(tx_done) begin
            cur_txdata_fsm <= TXDATA_DONE;
         end
      end
      TXDATA_DONE: begin
         cmd_txdata_done <= 1'b1;
         cur_txdata_fsm <= TXDATA_IDLE;
      end
      endcase
   end
end









endmodule