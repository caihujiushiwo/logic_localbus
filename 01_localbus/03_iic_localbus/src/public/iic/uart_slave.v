module uart_slave #(
    parameter BAUD_RATE = 115200,
    parameter CLK_FREQ = 50000000
)(
    input sys_clk,
    input rst_n,
    
    input uart_rx,
    output reg [7:0] rx_data,
    output reg rx_data_valid,
    output testpin
);


// 计算波特率分频值
localparam BAUD_CNT_DIVISOR = CLK_FREQ / BAUD_RATE + 1;  // 25000000 / 115200 +1 = 218
localparam BAUD_CNT_DIVISOR_HALF = BAUD_CNT_DIVISOR / 2; // 109

reg [15:0] cnt_divisor;
reg baud_tick;
reg baud_tick_half;
assign testpin = uart_rx_dly[2];


// 波特率发生器
always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		cnt_divisor 	<= 16'h0;
		baud_tick 		<= 1'b0;
		baud_tick_half	<= 1'b0;
	end
	else begin
		if((cnt_divisor == BAUD_CNT_DIVISOR - 1) || rx_start_tri) begin
			baud_tick 	<= 1'b1;
			cnt_divisor	<= 16'h0;
		end
		else begin
			baud_tick 	<= 1'b0;
			cnt_divisor <= cnt_divisor + 1;
            if(cnt_divisor == BAUD_CNT_DIVISOR_HALF - 1) begin
                baud_tick_half <= 1'b1;
            end
            else begin
                baud_tick_half <= 1'b0;
            end
		end
	end
end

// 打拍
reg [2:0] uart_rx_dly;
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n) begin
        uart_rx_dly <= 3'h0;
    end
    else begin
        uart_rx_dly <= {uart_rx_dly[1:0], uart_rx};
    end
end

// 检测uart下降沿开始位
wire rx_start_tri;
wire rx_start_neg;

assign rx_start_neg = uart_rx_dly[2] & (~uart_rx_dly[1]);
assign rx_start_tri = (cur_rx_fsm == RX_IDLE) ? rx_start_neg : 1'b0 ;

// 接受状态机
localparam RX_IDLE 	= 3'h0;
localparam RX_START = 3'h1;
localparam RX_RDATA = 3'h2;
localparam RX_STOP 	= 3'h3;
localparam RX_DONE	= 3'h4;

reg [2:0]   cur_rx_fsm;
reg [7:0]   rx_data_buff;
//reg [7:0]   rx_data;
reg [3:0]   rx_cnt ;


always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		rx_data_buff 	<= 8'hff;
        rx_data     	<= 8'h0;
		cur_rx_fsm	    <= 3'h0;
		rx_cnt		    <= 4'h0;
        rx_data_valid <= 1'b0;
	end
	else begin
		case(cur_rx_fsm)
			RX_IDLE: begin
                rx_data_valid <= 1'b0;
				if(rx_start_tri) begin
					cur_rx_fsm <= RX_START;
				end
				else
					cur_rx_fsm <= RX_IDLE;
			end
			RX_START: begin
				if(baud_tick_half) begin
					if(!uart_rx_dly[2]) begin
						cur_rx_fsm <= RX_RDATA;
					end
					else
						cur_rx_fsm <= RX_IDLE;
				end
			end
			RX_RDATA: begin
				if(baud_tick_half) begin
					rx_data_buff <= {uart_rx_dly[2], rx_data_buff[7:1]};
					rx_cnt <= rx_cnt + 1;
					if(rx_cnt == 7) begin
						cur_rx_fsm <= RX_STOP;
						rx_cnt <= 4'd0;
					end
				end
			end
			RX_STOP: begin
				if(baud_tick_half) begin
					if(uart_rx_dly[2]) begin
						cur_rx_fsm <= RX_DONE;
					end
					else
						cur_rx_fsm <= RX_IDLE;
				end
			end
			RX_DONE: begin
				cur_rx_fsm <= RX_IDLE;
				rx_data <= rx_data_buff;
                rx_data_valid <= 1'b1;
                rx_data_buff 	<= 8'hff;
			end
		endcase
	end
end

endmodule