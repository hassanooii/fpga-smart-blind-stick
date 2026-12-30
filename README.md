# FPGA-Based Smart Blind Stick

**5 Stack · Team 51 · CSEN 605 Digital System Design · German University in Cairo · Winter 2026**

A VHDL prototype that uses vibration to signal an obstacle and a repeating sound to help locate a dropped cane. A Terasic DE10-Lite runs the control logic at 50 MHz on an Intel MAX 10 FPGA.

| Complete prototype | FPGA and sensor wiring |
| --- | --- |
| <img src="prototype.jpg" alt="Assembled cane" width="200"> | <img src="electronics.jpg" alt="DE10-Lite and breadboards" width="430"> |

## How it works

- **Obstacle:** The HC-SR04 echo duration is compared against a 50 cm threshold. Nearby objects trigger vibration, a steady LED and ALERT on the seven-segment displays.
- **Dropped cane:** An ADXL345 accelerometer over SPI or an external tilt input triggers DROP. A short–short–long buzzer pattern repeats alongside a flashing LED until recovery by touch or button.
- **Priority:** Power off overrides drop detection, which overrides the obstacle alert. The six-state controller includes timed startup and shutdown messages.

## Explore the design

[Top level](blind_stick_top.vhd) · [State machine](stick_fsm.vhd) · [Ranging](ultrasonic.vhd) · [SPI](adxl345_spi.vhd) · [Free fall](accel_drop.vhd) · [Testbench](tb_blind_stick.vhd)

## Simulation

In ModelSim, change to this directory and enter `do run_sim.do`. The script compiles VHDL-2008 sources and loads the waveform signals. Inspect the transcript for assertion failures and the simulation completion message. The testbench uses shortened timing and an external drop input. It does not emulate the full accelerometer.

## Quartus

Open `blind_stick_top.qpf` in Quartus Prime Lite 25.1. Check the device (10M50DAF484C7G) and pin assignments in the QSF before compiling. The archived fitter summary reports 428 registers and approximately 1% logic element usage.

The team documented ten simulation scenarios and hardware checks for power, obstacle warnings, drop detection, recovery and reset. This is an academic prototype, not a validated mobility aid.
