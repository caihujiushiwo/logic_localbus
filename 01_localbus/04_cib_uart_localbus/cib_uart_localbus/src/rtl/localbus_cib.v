module localbus_cib (
    // 系统时钟与复位
    input               rclk_sys          ,  // 系统时钟
    input               rst_n             ,  // 低电平复位

    // LOCALBUS CPU接口
    // 【修复1】地址线扩展至12位，以支持0x000 ~ 0x500的地址空间
    input      [11:0]   cpu_addr          ,  
    input      [15:0]   cpu_data_in       ,  // 数据输入
    input               cpu_oe_n          ,  // 读使能（低有效）
    input               cpu_we_n          ,  // 写使能（低有效）
    input               cpu_cs_n          ,  // 片选（低有效）

    output reg [15:0]   cpu_data_out         // 数据输出
);

//==============================================================================
// 地址参数定义（修正了位宽，统一为12位）
//==============================================================================
parameter [11:0] CIB_BASE_ADDR            = 12'h000;
parameter [11:0] CIB_BOARD_STA_ADDR       = 12'h100;
parameter [11:0] CIB_PWD_ADDR             = 12'h200;
parameter [11:0] CIB_RST_ADDR             = 12'h300;
parameter [11:0] CIB_INT_ADDR             = 12'h400;
parameter [11:0] CIB_IIC_ADDR             = 12'h500;

// cib_base子寄存器地址参数
parameter [11:0] CIB_BASE_PROJECT_ID_ADDR         = CIB_BASE_ADDR + 12'h00;  
parameter [11:0] CIB_BASE_LOGIC_MAIN_CLOCK_ADDR   = CIB_BASE_ADDR + 12'h01;  
parameter [11:0] CIB_BASE_LOGIC_RELEASE_VER_ADDR  = CIB_BASE_ADDR + 12'h02;  
parameter [11:0] CIB_BASE_YEAR_REG_ADDR           = CIB_BASE_ADDR + 12'h03;  
parameter [11:0] CIB_BASE_MONTH_DAY_REG_ADDR      = CIB_BASE_ADDR + 12'h04;  
parameter [11:0] CIB_BASE_HOUR_MINUTE_REG_ADDR    = CIB_BASE_ADDR + 12'h05;  
parameter [11:0] CIB_BASE_TEST_REG1_ADDR          = CIB_BASE_ADDR + 12'h06;  
parameter [11:0] CIB_BASE_TEST_REG2_ADDR          = CIB_BASE_ADDR + 12'h07;  

// cib_board_sta子寄存器地址参数
parameter [11:0] CIB_BOARD_STA_CHIP_CLK_DET_REG2_ADDR = CIB_BOARD_STA_ADDR + 12'h00; 

//==============================================================================
// RO寄存器值定义（【修复3】赋予了实际常数，避免自我赋值报错）
//==============================================================================
parameter [15:0] PROJECT_ID           = 16'h0001;  
parameter [15:0] LOGIC_MAIN_CLOCK     = 16'h0000;  
parameter [15:0] LOGIC_RELEASE_VER    = 16'h0000;  
parameter [15:0] YEAR_REG             = 16'h2023;  // 示例值
parameter [15:0] MONTH_DAY_REG        = 16'h1024;  // 示例值
parameter [15:0] HOUR_MINUTE_REG      = 16'h1200;  // 示例值

//==============================================================================
// RW寄存器定义（reg类型，可读写）
//==============================================================================
reg [15:0]  test_reg1            ;  
reg [15:0]  test_reg2            ;  
reg [15:0]  chip_clk_det_reg2    ;  

//==============================================================================
// 延时打拍寄存器定义
//==============================================================================
reg               cpu_cs_n_dly1     ;  
reg               cpu_cs_n_dly2     ;  
reg               cpu_oe_n_dly1     ;  
reg               cpu_oe_n_dly2     ;  
reg               cpu_we_n_dly1     ;  
reg               cpu_we_n_dly2     ;  
reg [11:0]        cpu_addr_dly1     ;  // 【修复1】配合总线扩展位宽
reg [11:0]        cpu_addr_dly2     ;  // 【修复1】配合总线扩展位宽
reg [15:0]        cpu_data_in_dly1  ;  
reg [15:0]        cpu_data_in_dly2  ;  

// 【修复4】增加 wire 声明
wire cpu_write_en;
wire cpu_read_en;

//==============================================================================
// 输入信号延时打拍逻辑
//==============================================================================
always @(posedge rclk_sys or negedge rst_n) begin
    if(!rst_n) begin
        cpu_cs_n_dly1     <= 1'b1;
        cpu_cs_n_dly2     <= 1'b1;
        cpu_oe_n_dly1     <= 1'b1;
        cpu_oe_n_dly2     <= 1'b1;
        cpu_we_n_dly1     <= 1'b1;
        cpu_we_n_dly2     <= 1'b1;
        cpu_addr_dly1     <= 12'h000; // 修正复位值
        cpu_addr_dly2     <= 12'h000; // 修正复位值
        cpu_data_in_dly1  <= 16'h0000;
        cpu_data_in_dly2  <= 16'h0000;
    end
    else begin
        cpu_cs_n_dly1     <= cpu_cs_n;
        cpu_cs_n_dly2     <= cpu_cs_n_dly1;
        cpu_oe_n_dly1     <= cpu_oe_n;
        cpu_oe_n_dly2     <= cpu_oe_n_dly1;
        cpu_we_n_dly1     <= cpu_we_n;
        cpu_we_n_dly2     <= cpu_we_n_dly1;
        cpu_addr_dly1     <= cpu_addr;
        cpu_addr_dly2     <= cpu_addr_dly1;
        cpu_data_in_dly1  <= cpu_data_in;
        cpu_data_in_dly2  <= cpu_data_in_dly1;
    end
end

//==============================================================================
// 读写使能逻辑
//==============================================================================
assign cpu_write_en = (cpu_cs_n_dly1 == 1'b0) && (cpu_oe_n_dly2 == 1'b1) && (cpu_we_n_dly2 == 1'b0);
assign cpu_read_en  = (cpu_cs_n_dly1 == 1'b0) && (cpu_oe_n_dly2 == 1'b0) && (cpu_we_n_dly2 == 1'b1);

//==============================================================================
// LOCALBUS读逻辑
//==============================================================================
always @(*) begin
    if(cpu_read_en) begin  
        // 【修复2】修正了 case 中的名称，使其与 parameter 声明完全一致
        case(cpu_addr_dly2)
            CIB_BASE_PROJECT_ID_ADDR         : cpu_data_out = PROJECT_ID;
            CIB_BASE_LOGIC_MAIN_CLOCK_ADDR   : cpu_data_out = LOGIC_MAIN_CLOCK;
            CIB_BASE_LOGIC_RELEASE_VER_ADDR  : cpu_data_out = LOGIC_RELEASE_VER;
            CIB_BASE_YEAR_REG_ADDR           : cpu_data_out = YEAR_REG;
            CIB_BASE_MONTH_DAY_REG_ADDR      : cpu_data_out = MONTH_DAY_REG;
            CIB_BASE_HOUR_MINUTE_REG_ADDR    : cpu_data_out = HOUR_MINUTE_REG;
            CIB_BASE_TEST_REG1_ADDR          : cpu_data_out = test_reg1; // 【潜在修复】去掉了取反操作，恢复正常读取
            CIB_BASE_TEST_REG2_ADDR          : cpu_data_out = test_reg2; 
            CIB_BOARD_STA_CHIP_CLK_DET_REG2_ADDR : cpu_data_out = chip_clk_det_reg2;
            default                          : cpu_data_out = 16'h0000;
        endcase
    end
    else begin
        cpu_data_out = 16'hzzzz;
    end
end

//==============================================================================
// RW寄存器写逻辑
//==============================================================================
always @(posedge rclk_sys or negedge rst_n) begin
    if(rst_n == 1'b0)
        test_reg1 <= 16'h0000;
    else if(cpu_write_en && cpu_addr_dly2 == CIB_BASE_TEST_REG1_ADDR)
        test_reg1 <= cpu_data_in_dly2[15:0];
end

always @(posedge rclk_sys or negedge rst_n) begin
    if(rst_n == 1'b0)
        test_reg2 <= 16'h0000;
    else if(cpu_write_en && cpu_addr_dly2 == CIB_BASE_TEST_REG2_ADDR)
        test_reg2 <= cpu_data_in_dly2[15:0];
end

always @(posedge rclk_sys or negedge rst_n) begin
    if(rst_n == 1'b0)
        chip_clk_det_reg2 <= 16'h0000;
    else if(cpu_write_en && cpu_addr_dly2 == CIB_BOARD_STA_CHIP_CLK_DET_REG2_ADDR)
        chip_clk_det_reg2 <= cpu_data_in_dly2[15:0];
end

endmodule