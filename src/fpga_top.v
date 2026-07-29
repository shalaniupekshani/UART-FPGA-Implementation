module fpga_top (
    input  wire        CLOCK_50,
    input  wire        KEY0,       
    input  wire        KEY1,       
    input  wire [3:0]  SW,         
    
    input  wire        GPIO_0_1,   
    output wire        GPIO_0_0,   
    
    output wire [7:0]  LED,        
    output wire [6:0]  HEX0,       
    output wire [6:0]  HEX1        
);

    wire reset_n;
    wire tx_busy, rx_ready, p_error, p_bit;
    wire [7:0] rx_data; 
    reg  tx_trigger;

    // --- 1. Debouncing ---
    reg [7:0] k0_sr, k1_sr;
    always @(posedge CLOCK_50) begin
        k0_sr <= {k0_sr[6:0], KEY0};
        k1_sr <= {k1_sr[6:0], KEY1};
    end
    assign reset_n = (k0_sr == 8'hFF); 
    wire send_btn  = (k1_sr == 8'h00);

    // --- 2. Edge Detection ---
    reg btn_prev;
    always @(posedge CLOCK_50) begin
        btn_prev <= send_btn;
        tx_trigger <= (send_btn && !btn_prev && !tx_busy);
    end

    // --- 3. Instantiate the UART Core ---
    uart_core #(
        .CLK_FREQ(50_000_000),
        .BAUD_RATE(9600) 
    ) my_uart (
        .clk(CLOCK_50),
        .reset_n(reset_n),
        .tx_start(tx_trigger),
        .tx_data_in({4'b0000, SW}),           
        .tx_pin(GPIO_0_0),
        .tx_busy(tx_busy),
        .rx_pin(GPIO_0_1),
        .rx_data_out(rx_data),
        .rx_ready(rx_ready),
        .parity_error(p_error),
        .rx_parity_bit(p_bit)      
    );

    // --- 4. Output Latch (Catches the Error and Data) ---
    reg [7:0] display_reg;
    reg       latched_error;

    always @(posedge CLOCK_50 or negedge reset_n) begin
        if (!reset_n) begin
            display_reg   <= 8'h00;
            latched_error <= 1'b0;
        end else if (rx_ready) begin
            display_reg   <= {p_bit, 3'b000, rx_data[3:0]};
            latched_error <= p_error; // Lock in the error flag
        end
    end
    
    assign LED = display_reg;

    // --- 5. The Display Multiplexer (UPDATED FOR DASH) ---
    wire [6:0] normal_seg_data;
    wire [6:0] zero_seg_data;

    
    hex_to_7seg disp0 (.hex_digit(display_reg[3:0]), .seg(normal_seg_data));
    hex_to_7seg disp1 (.hex_digit(4'h0), .seg(zero_seg_data));

    
    assign HEX0 = (latched_error == 1'b1) ? 7'b0111111 : normal_seg_data;
    
    
    assign HEX1 = zero_seg_data;

endmodule