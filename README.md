# UART Implementation in FPGA

## Overview

This project implements a **UART (Universal Asynchronous Receiver-Transmitter) transceiver** in Verilog HDL, verified through functional simulation and deployed on an FPGA. The design supports asynchronous serial communication with configurable baud rate, and was further validated by interfacing with another group's hardware and analyzing signal timing on an oscilloscope.

## UART Frame Structure

| Field | Logic Level | Description |
|---|---|---|
| Idle State | 1 | Line remains high when no transmission occurs |
| Start Bit | 0 | Driven low to signal the beginning of a frame |
| Data Bits | 0/1 | 8 bits of payload data (LSB first) |
| Parity Bit | 0/1 | Even parity, computed via XOR reduction |
| Stop Bit | 1 | Driven high to indicate end of frame |

## System Architecture

### UART Transmitter (5-state FSM)
- `s_IDLE` → `s_START` → `s_DATA` → `s_PARITY` → `s_STOP`
- Shifts out 8 data bits LSB-first, appends an even parity bit, then a stop bit.

### UART Receiver (5-state FSM)
- Synchronizes the incoming line with a 2-stage shift register.
- Validates the start bit at the mid-point of the bit period.
- Samples data bits and the parity bit at the center of each bit period.
- Confirms the stop bit and asserts `rx_ready` on successful reception.

### Baud Rate & Clock Constraints
```
CLKS_PER_BIT = CLK_FREQ / BAUD_RATE = 50,000,000 / 9600 ≈ 5208 cycles
```

### Timing Control
- **Transmitter:** counts up to `CLKS_PER_BIT - 1` using `tx_timer`.
- **Receiver:** samples the start bit at `CLKS_PER_BIT/2 - 1`, subsequent bits at `CLKS_PER_BIT - 1`.

## Repository Structure

```
.
├── uart_core.v        # Core UART transceiver (TX + RX FSMs)
├── fpga_top.v          # Top-level module: debouncing, edge detection,
│                        # UART instantiation, 7-segment display driver
├── hex_to_7seg.v        # Hex-to-seven-segment display decoder
├── tb_uart_core.v       # Testbench (loopback + error injection)
└── docs/                # Pin assignment, simulation & oscilloscope captures
```

## Module Descriptions

| Module | Description |
|---|---|
| `uart_core` | Parameterized (`CLK_FREQ`, `BAUD_RATE`) UART TX/RX core with parity error detection |
| `fpga_top` | Top-level wrapper: key debouncing, transmit-trigger edge detection, LED/7-segment output display |
| `hex_to_7seg` | Combinational hex-digit to 7-segment decoder |
| `tb_uart_core` | Testbench exercising normal transmission and parity-error injection via `rx_pin = tx_pin ^ inject_error` |

## Simulation

The testbench verifies:
1. **Reset/Initialization** – `reset_n` de-asserted at t = 100 ns, transceiver enters `IDLE` with `tx_pin` high.
2. **Normal Transmission** – Byte `8'h05` transmitted at t = 120 ns; correct even parity generated and `rx_ready` asserted on successful reception.
3. **Error Injection** – Byte `8'h09` transmitted (~t = 45,000 ns) with the receive line corrupted, correctly triggering the `parity_error` flag.

Run in ModelSim (or your simulator of choice):
```
vlog uart_core.v tb_uart_core.v
vsim tb_uart_core
run -all
```

## FPGA Implementation

- Synthesized and deployed on a DE-series FPGA board.
- Verified via GPIO loopback and FPGA-to-FPGA communication with another group's board.
- TX line waveform validated on a digital oscilloscope, confirming distinct idle-high / start-bit-low logic levels for accurate bit sampling.

See `docs/` for pin assignment, simulation waveforms, and oscilloscope captures.

## Results

The UART transceiver reliably achieved asynchronous communication at **9600 baud**, with correct start/data/parity/stop bit handling and functional parity-error detection, verified through both simulation and physical FPGA-to-FPGA hardware testing.
