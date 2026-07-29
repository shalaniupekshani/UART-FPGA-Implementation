module uart_core #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 9600 
)(
    input  wire       clk,
    input  wire       reset_n,    
    
    // TX Ports
    input  wire       tx_start,
    input  wire [7:0] tx_data_in,   
    output reg        tx_pin,
    output reg        tx_busy,
    
    // RX Ports
    input  wire       rx_pin,
    output reg  [7:0] rx_data_out,  
    output reg        rx_ready,
    output reg        parity_error,
    output reg        rx_parity_bit 
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    
    localparam s_IDLE   = 3'd0;
    localparam s_START  = 3'd1;
    localparam s_DATA   = 3'd2;
    localparam s_PARITY = 3'd3;
    localparam s_STOP   = 3'd4;

    // --- RX Synchronizer ---
    reg rx_sync_1, rx_sync_2;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rx_sync_1 <= 1'b1;
            rx_sync_2 <= 1'b1;
        end else begin
            rx_sync_1 <= rx_pin;
            rx_sync_2 <= rx_sync_1;
        end
    end

    // --- TX Logic ---
    reg [2:0]  tx_state;
    reg [15:0] tx_timer;
    reg [2:0]  tx_bit_idx; 
    reg [7:0]  tx_buffer;  

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            tx_state   <= s_IDLE;
            tx_pin     <= 1'b1;
            tx_busy    <= 1'b0;
            tx_timer   <= 0;
            tx_bit_idx <= 0;
            tx_buffer  <= 0;
        end else begin
            case (tx_state)
                s_IDLE: begin
                    tx_pin  <= 1'b1;
                    tx_busy <= 1'b0;
                    if (tx_start) begin
                        tx_buffer <= tx_data_in;
                        tx_busy   <= 1'b1;
                        tx_state  <= s_START;
                    end
                end
                s_START: begin
                    tx_pin <= 1'b0;
                    if (tx_timer < CLKS_PER_BIT - 1) tx_timer <= tx_timer + 1;
                    else begin
                        tx_timer <= 0;
                        tx_state <= s_DATA;
                    end
                end
                s_DATA: begin
                    tx_pin <= tx_buffer[tx_bit_idx];
                    if (tx_timer < CLKS_PER_BIT - 1) tx_timer <= tx_timer + 1;
                    else begin
                        tx_timer <= 0;
                        if (tx_bit_idx < 7) tx_bit_idx <= tx_bit_idx + 1; 
                        else begin
                            tx_bit_idx <= 0;
                            tx_state   <= s_PARITY;
                        end
                    end
                end
                s_PARITY: begin
                    tx_pin <= ^tx_buffer; 
                    if (tx_timer < CLKS_PER_BIT - 1) tx_timer <= tx_timer + 1;
                    else begin
                        tx_timer <= 0;
                        tx_state <= s_STOP;
                    end
                end
                s_STOP: begin
                    tx_pin <= 1'b1;
                    if (tx_timer < CLKS_PER_BIT - 1) tx_timer <= tx_timer + 1;
                    else begin
                        tx_timer <= 0;
                        tx_state <= s_IDLE;
                    end
                end
                default: tx_state <= s_IDLE;
            endcase
        end
    end

    // --- RX Logic ---
    reg [2:0]  rx_state;
    reg [15:0] rx_timer;
    reg [2:0]  rx_bit_idx;
    reg [7:0]  rx_buffer; 

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rx_state      <= s_IDLE;
            rx_timer      <= 0;
            rx_bit_idx    <= 0;
            rx_ready      <= 1'b0;
            rx_data_out   <= 8'h00;
            rx_buffer     <= 8'h00;
            parity_error  <= 1'b0;
            rx_parity_bit <= 1'b0; 
        end else begin
            rx_ready <= 1'b0;
            case (rx_state)
                s_IDLE: begin
                    rx_timer   <= 0;
                    rx_bit_idx <= 0;
                    if (rx_sync_2 == 1'b0) rx_state <= s_START;
                end
                s_START: begin
                    if (rx_timer == (CLKS_PER_BIT / 2) - 1) begin
                        if (rx_sync_2 == 1'b0) begin
                            rx_timer <= 0;
                            rx_state <= s_DATA;
                        end else rx_state <= s_IDLE;
                    end else rx_timer <= rx_timer + 1;
                end
                s_DATA: begin
                    if (rx_timer < CLKS_PER_BIT - 1) rx_timer <= rx_timer + 1;
                    else begin
                        rx_timer <= 0;
                        rx_buffer[rx_bit_idx] <= rx_sync_2;
                        if (rx_bit_idx < 7) rx_bit_idx <= rx_bit_idx + 1; 
                        else rx_state <= s_PARITY;
                    end
                end
                s_PARITY: begin
                    if (rx_timer < CLKS_PER_BIT - 1) rx_timer <= rx_timer + 1;
                    else begin
                        rx_timer <= 0;
                        rx_parity_bit <= rx_sync_2;               
                        parity_error  <= (rx_sync_2 != ^rx_buffer); 
                        rx_state <= s_STOP;
                    end
                end
                s_STOP: begin
                    if (rx_timer < CLKS_PER_BIT - 1) rx_timer <= rx_timer + 1;
                    else begin
                        rx_timer    <= 0;
                        rx_data_out <= rx_buffer;
                        rx_ready    <= 1'b1;
                        rx_state    <= s_IDLE;
                    end
                end
                default: rx_state <= s_IDLE;
            endcase
        end
    end
endmodule