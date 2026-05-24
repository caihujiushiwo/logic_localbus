module uart_master #(
    parameter BAUD_RATE = 115200,
    parameter CLK_FREQ = 50000000
)(
    input sys_clk,
    input rst_n,
    
    input [7:0] tx_data,
    input tx_flag,
    output reg tx_done,
    output reg uart_tx
);

// 计算波特率分频值
localparam BAUD_CNT_DIVISOR = CLK_FREQ / BAUD_RATE + 1;  // 25000000 / 115200 +1 = 218
localparam BAUD_CNT_DIVISOR_HALF = BAUD_CNT_DIVISOR / 2; // 109

reg [15:0] cnt_divisor_tx;
reg baud_tick_tx;


// 波特率发生器
always @(posedge sys_clk or negedge rst_n) begin
	if(!rst_n) begin
		cnt_divisor_tx 	<= 16'd0;
		baud_tick_tx 		<= 1'b0;
	end
	else begin
        baud_tick_tx <= 1'b0;
        cnt_divisor_tx <= 16'd0;
        if(tx_en) begin
            if(cnt_divisor_tx == BAUD_CNT_DIVISOR - 1) begin
                baud_tick_tx <= 1'b1;
                cnt_divisor_tx <= 16'd0;
            end
            else begin
                baud_tick_tx <= 1'b0;
                cnt_divisor_tx <= cnt_divisor_tx + 1;
            end
        end
	end
end


// tx_flag打拍，上升沿触发
reg tx_flag_dly;
reg tx_flag_dly2;
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_flag_dly <= 1'b0;
        tx_flag_dly2 <= 1'b0;
    end
    else begin
        tx_flag_dly <= tx_flag;
        tx_flag_dly2 <= tx_flag_dly;
    end
end

wire tx_flag_pos = tx_flag_dly & ~tx_flag_dly2;

// tx_flag_pos触发发送，持续到发送完成
reg tx_en;
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_en <= 1'b0;
    end
    else begin
        if(tx_flag_pos) begin
            tx_en <= 1'b1;
        end
        else if(cur_tx_fsm == TX_DONE) begin
            tx_en <= 1'b0;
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
        tx_done <= 1'b0;
	end
    else begin
            case(cur_tx_fsm)
                TX_IDLE: begin
                    uart_tx <= 1'b1;
                    tx_done <= 1'b0;
                    if(tx_en) begin
                        cur_tx_fsm <= TX_START;
                    end
                end
                TX_START: begin
                    uart_tx <= 1'b0;
                    if(baud_tick_tx) begin
                        tx_data_cnt <= 4'h0;
                        cur_tx_fsm <= TX_TDATA;
                    end
                end
                TX_TDATA: begin
                    uart_tx <= tx_data[tx_data_cnt];
                    if(baud_tick_tx) begin
                        if(tx_data_cnt == 4'h7) begin
                            cur_tx_fsm <= TX_STOP;
                        end
                        else begin
                            tx_data_cnt <= tx_data_cnt + 1;
                        end
                    end
                end
                TX_STOP: begin
                    uart_tx <= 1'b1;
                    if(baud_tick_tx) begin
                        cur_tx_fsm <= TX_DONE;
                    end
                end
                TX_DONE: begin
                    tx_done <= 1'b1;
                    cur_tx_fsm <= TX_IDLE;
                end
            endcase
    end
end
endmodule