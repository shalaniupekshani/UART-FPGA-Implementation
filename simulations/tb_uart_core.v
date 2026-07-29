`timescale 1ns / 1ps

module tb_uart_core();

    reg clk;
    reg reset_n;
    reg tx_start;
    reg [7:0] tx_data_in;

    wire tx_pin;
    wire tx_busy;
    wire [7:0] rx_data_out;
    wire rx_ready;
    wire parity_error;
    wire rx_parity_bit;

    reg inject_error;
    wire rx_pin = tx_pin ^ inject_error;

    
    uart_core #(
        .CLK_FREQ(50_000_000),
        .BAUD_RATE(115200) 
    ) uut (
        .clk(clk),
        .reset_n(reset_n),
        .tx_start(tx_start),
        .tx_data_in(tx_data_in),
        .tx_pin(tx_pin),
        .tx_busy(tx_busy),
        .rx_pin(rx_pin),
        .rx_data_out(rx_data_out),
        .rx_ready(rx_ready),
        .parity_error(parity_error),
        .rx_parity_bit(rx_parity_bit)
    );

    
    always #10 clk = ~clk;

    initial begin
        
        clk = 0;
        reset_n = 0;
        tx_start = 0;
        tx_data_in = 8'h00;
        inject_error = 0; 
		  
        #100;
        reset_n = 1;
        #100;
        
        tx_data_in = 8'h05;
        tx_start = 1;
        #20 tx_start = 0;

        
        wait(rx_ready == 1'b1);
       
        #1000;
        
        tx_data_in = 8'h09;
        tx_start = 1;
        #20 tx_start = 0;

        #45000; 
        
        inject_error = 1; 
        #8000; 
        inject_error = 0; 

        wait(rx_ready == 1'b1);
        
        #1000;
        $stop;
    end

endmodule