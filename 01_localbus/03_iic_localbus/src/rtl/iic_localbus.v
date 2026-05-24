module iic_localbus (
    input sys_clk,
    input rst_n,
    
    input uart_rx,
    output uart_tx,

    output testpin,
    output testpin1,
    output reg testpin2,
    output testpin3

);


    
reg [15:0] rx_cmd[0:2];
reg [2:0] rx_cmd_cnt;


reg [7:0] rx_data[0:4];
reg [2:0] rx_data_cnt;

wire [7:0] rx_data_buff;
wire rx_data_valid;

uart_slave u_uart_slave (
   .sys_clk(sys_clk),
   .rst_n(rst_n),
   .uart_rx(uart_rx),
   .rx_data(rx_data_buff),
   .rx_data_valid(rx_data_valid)
   //.testpin(testpin1)
);

// 接受命令解析状态机


uart_master u_uart_master (
   .sys_clk(sys_clk),
   .rst_n(rst_n),
   .tx_data(rx_data[3]),
   .tx_flag(rx_data_valid),
   .uart_tx(uart_tx)
);


//assign testpin = rx_data_valid;
// assign testpin = rx_data_valid;
// assign testpin1 = fsm_start;
// assign testpin3 = fsm_data_start;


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
               if(rx_data_cnt == 3'h3) begin
                  cur_cmd_fsm <= CMD_DATA;
                  rx_data_cnt <= 3'h0;
               end
            end
         end
         CMD_DATA: begin
            if(rx_data[3] == 8'h0D) begin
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
         end
         CMD_DONE: begin
            cmd_valid_flag <= 1'b0;
            cur_cmd_fsm <= CMD_IDLE;
         end
      endcase
   end
end

// test cmd

// reg [15:0] testcmd_cnt;
// reg cmd_test_flag;
// always @(posedge sys_clk or negedge rst_n) begin
//    if (!rst_n) begin
//       cmd_test_flag <= 1'b0;
//    end
//    else begin
//       if(cmd_valid_flag) begin
//          cmd_test_flag <= 1'b1;
//       end
//       else if(testcmd_cnt == 16'hf) begin
//          cmd_test_flag <= 1'b0;
//       end
//    end
// end


// always @(posedge sys_clk or negedge rst_n) begin
//    if (!rst_n) begin
//       testpin2 <= 1'b0;
//       testcmd_cnt <= 16'h0;
//    end
//    else begin
//       if(cmd_test_flag) begin
//          testpin2 <= rx_cmd[0][testcmd_cnt];
//          testcmd_cnt <= testcmd_cnt + 1;
//          if(testcmd_cnt == 16'hf) begin
//             testcmd_cnt <= 16'h0;
//          end
//       end
//       else begin
//          testpin2 <= 1'b0;
//       end
//    end
// end





endmodule