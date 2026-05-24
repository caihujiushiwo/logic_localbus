module uart_test #(
    parameter BAUD_RATE = 115200,
    parameter CLK_FREQ = 50000000
)(
    input sys_clk,
    input rst_n,
    
    input uart_rx,
    output reg uart_tx,
    

	output reg test_pin,
    output reg test_pin1,
    output reg test_pin2,
	output reg led0
   );


// 计算波特率分频值
localparam BAUD_CNT_DIVISOR = CLK_FREQ / BAUD_RATE + 1;  // 25000000 / 115200 +1 = 218
localparam BAUD_CNT_DIVISOR_HALF = BAUD_CNT_DIVISOR / 2; // 109

reg [15:0] cnt_divisor;
reg baud_tick;
reg baud_tick_half;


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
		//baud_tick_half <= (cnt_divisor == BAUD_CNT_DIVISOR_HALF - 1);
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
reg [7:0]   rx_data;
reg [3:0]   rx_cnt ;




always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		rx_data_buff 	<= 8'hff;
        rx_data     	<= 8'h0;
		cur_rx_fsm	    <= 3'h0;
		rx_cnt		    <= 4'h0;
	end
	else begin
		case(cur_rx_fsm)
			RX_IDLE: begin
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
                rx_data_buff 	<= 8'hff;
			end
		endcase
	end
end

always @(posedge sys_clk or negedge rst_n) begin
	if (!rst_n) begin
		test_pin <= 1'b0;
        test_pin1 <= 1'b0;
        test_pin2 <= 1'b0;
	end
	else begin
        test_pin  <= uart_tx;
        test_pin1 <= tx_tri;
        test_pin2 <= baud_tick_half_tx;
    end
		
end



//-----------------------------------------------------发送测试

// 计算波特率分频值

reg [15:0] cnt_divisor_tx;
reg baud_tick_tx;
reg baud_tick_half_tx;


// 波特率发生器
always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		cnt_divisor_tx 	<= 16'd0;
		baud_tick_tx 		<= 1'b0;
		baud_tick_half_tx	<= 1'b0;
	end
	else begin
		if((cnt_divisor_tx == BAUD_CNT_DIVISOR - 1) || tx_flag) begin
			baud_tick_tx 	<= 1'b1;
			cnt_divisor_tx	<= 16'h0;
		end
		else begin
			baud_tick_tx 	<= 1'b0;
			cnt_divisor_tx <= cnt_divisor_tx + 1;
            if(cnt_divisor_tx == BAUD_CNT_DIVISOR_HALF - 1) begin
                baud_tick_half_tx <= 1'b1;
            end
            else begin
                baud_tick_half_tx <= 1'b0;
            end
		end
	end
end

// 发送模块测试
reg tx_flag;
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_flag <= 1'b0;
    end
    else begin
        if(cur_rx_fsm == RX_DONE) begin
            tx_flag <= 1'b1;
        end
        else begin
        tx_flag <= 1'b0;
        end
    end
end


reg tx_tri;
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_tri <= 1'b0;
    end
    else begin
        if(tx_flag) begin
            tx_tri <= 1'b1;
        end
        else if(cur_tx_fsm == TX_DONE) begin
            tx_tri <= 1'b0;
        end
    end
end

// 发送状态机
localparam TX_IDLE 	= 3'h0;
localparam TX_START = 3'h1;
localparam TX_TDATA = 3'h2;
localparam TX_STOP 	= 3'h3;
localparam TX_DONE 	= 3'h4;
reg [2:0] cur_tx_fsm;
reg [3:0] tx_data_cnt;

always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		cur_tx_fsm <= 3'h0;
        tx_data_cnt <= 4'h0;
        uart_tx <= 1'b1;
	end
    else begin
        if(tx_tri) begin
            case(cur_tx_fsm)
                TX_IDLE: begin
                    cur_tx_fsm <= TX_START;
                end
                TX_START: begin
                    if(baud_tick_half_tx) begin
                        uart_tx <= 1'b0;
                        cur_tx_fsm <= TX_TDATA;
                    end
                end
                TX_TDATA: begin
                    if(tx_data_cnt == 4'h8) begin
                        cur_tx_fsm <= TX_STOP;
                        tx_data_cnt <= 4'h0;
                    end
                    else begin
                        if(baud_tick_half_tx) begin
                            uart_tx <= rx_data[tx_data_cnt];
                            tx_data_cnt <= tx_data_cnt + 1;
                        end
                    end
                end
                TX_STOP: begin
                    if(baud_tick_half_tx) begin
                        uart_tx <= 1'b1;
                        cur_tx_fsm <= TX_DONE;
                    end
                end
                TX_DONE: begin
                    cur_tx_fsm <= TX_IDLE;
                end
            endcase
        end
    end
end



endmodule