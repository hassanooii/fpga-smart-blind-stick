-- Smart Blind Stick - top level (DE10-Lite: 50 MHz clock, 6 x 7-segment)
-- ON/OFF: SW0 (up = ON, down = OFF) AND an EXTERNAL push button on JP1 (press = toggle). Either one can change the state at any time.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.stick_pkg.all;
 
entity blind_stick_top is
  generic (
    MSG_CYCLES    : positive  := 100_000_000;  -- 2 s
    DEB_CYCLES    : positive  := 1_000_000;    -- 20 ms
    DROP_CYCLES   : positive  := 100_000;   -- 2 ms
    CYCLES_PER_CM : positive  := 2915;
    TRIG_CYCLES   : positive  := 500;          -- 10 us
    US_PERIOD     : positive  := 3_000_000;    -- 60 ms
    THRESH_CM     : positive  := 50;
    STEP_CYCLES   : positive  := 5_000_000;    -- 100 ms
    TONE_HALF     : positive  := 12_500;       -- 2 kHz
    ACTIVE_BUZZER : boolean   := true;         -- TMB12A04 = active buzzer
    DROP_LEVEL   : std_logic := '0'           -- pin pulled up: 0 = drop (test wire to GND)
  );
  port (
    clk50      : in  std_logic;
    rst_n      : in  std_logic;   -- KEY1 (active low) system reset
    rst_ext_n  : in  std_logic;   -- external reset button on breadboard (active low)
    recover_n  : in  std_logic;   -- KEY0 (active low) recovery button
    touch_in   : in  std_logic;   -- TTP223 touch sensor OUT (active high, also = recovery)
    sw_on      : in  std_logic;   -- SW0
    btn_ext_n  : in  std_logic;   -- external momentary push button (active low, press = toggle ON/OFF)
    echo       : in  std_logic;   -- HC-SR04 echo (via divider)
    drop_in    : in  std_logic;   -- drop / tilt sensor
    trig       : out std_logic;   -- HC-SR04 trigger
    vib        : out std_logic;   -- vibration motor (via transistor)
    buzzer     : out std_logic;
    led_obs    : out std_logic;
    led_drop   : out std_logic;
    hex0, hex1, hex2, hex3, hex4, hex5 : out std_logic_vector(6 downto 0);
    -- on-board ADXL345 accelerometer (SPI)
    gs_cs_n    : out std_logic;
    gs_sclk    : out std_logic;
    gs_sdi     : out std_logic;   -- MOSI
    gs_sdo     : in  std_logic;   -- MISO
    led_id     : out std_logic;   -- lights when ADXL345 answers 0xE5
    -- external warning LEDs on the breadboard (same behavior as LEDR0 / LEDR1)
    led_obs_ext  : out std_logic;   -- steady ON in ALERT
    led_drop_ext : out std_logic    -- blinks in DROP
  );
end entity;
 
architecture rtl of blind_stick_top is
  signal sw_on_i                      : std_logic;   -- 1 = system requested ON
  signal btn_raw, btn_clean : std_logic;
  signal btn_prev                     : std_logic := '0';
  signal sw0_clean                    : std_logic;
  signal sw0_prev                     : std_logic := '0';
  signal btn_state                    : std_logic := '0';  -- toggled by the button
  signal sw_clean, rec_raw, rec_clean : std_logic;
  signal rst_raw, rst_clean, rst_sys  : std_logic;
  signal obstacle, dropped            : std_logic;
  signal drop_sw, drop_acc            : std_logic;
  signal ax, ay, az                   : signed(15 downto 0);
  signal a_valid, a_id_ok             : std_logic;
  signal led_obs_i                    : std_logic;
  signal msg                          : msg_t;
  signal drop_active, blink, buz      : std_logic;
begin
  -- recovery = KEY0 button OR touch sensor (touch the stick handle to clear DROP)
  rec_raw <= (not recover_n) or touch_in;

  -- external ON/OFF push button: active low on the pin (pressed = 0)
  btn_raw <= not btn_ext_n;             -- 1 = button pressed

  u_deb_btn : entity work.debounce
    generic map (CYCLES => DEB_CYCLES)
    port map (clk => clk50, d_in => btn_raw, d_out => btn_clean);

  -- SW0: debounce it so it can be used as an event source too
  u_deb_sw0 : entity work.debounce
    generic map (CYCLES => DEB_CYCLES)
    port map (clk => clk50, d_in => sw_on, d_out => sw0_clean);

  -- ON/OFF state, changed by EITHER input at any time:
  --   SW0 flipped up    -> ON      SW0 flipped down -> OFF
  --   push button press -> toggle (ON <-> OFF)
  -- Reset does NOT change this state: it keeps the current ON/OFF state.
  process (clk50)
  begin
    if rising_edge(clk50) then
      btn_prev <= btn_clean;
      sw0_prev <= sw0_clean;
      if btn_clean = '1' and btn_prev = '0' then
        btn_state <= not btn_state;
      elsif sw0_clean = '1' and sw0_prev = '0' then
        btn_state <= '1';
      elsif sw0_clean = '0' and sw0_prev = '1' then
        btn_state <= '0';
      end if;
    end if;
  end process;

  sw_on_i <= btn_state;

  -- external reset button: debounce, then combine with KEY1
  rst_raw <= not rst_ext_n;             -- 1 = button pressed

  u_deb_rst : entity work.debounce
    generic map (CYCLES => DEB_CYCLES)
    port map (clk => clk50, d_in => rst_raw, d_out => rst_clean);

  rst_sys <= rst_n and (not rst_clean); -- KEY1 or breadboard button resets
 
  u_deb_sw : entity work.debounce
    generic map (CYCLES => DEB_CYCLES)
    port map (clk => clk50, d_in => sw_on_i, d_out => sw_clean);
 
  u_deb_rec : entity work.debounce
    generic map (CYCLES => DEB_CYCLES)
    port map (clk => clk50, d_in => rec_raw, d_out => rec_clean);
 
  u_us : entity work.ultrasonic
    generic map (CYCLES_PER_CM => CYCLES_PER_CM, TRIG_CYCLES => TRIG_CYCLES,
                 PERIOD_CYCLES => US_PERIOD, THRESH_CM => THRESH_CM)
    port map (clk => clk50, rst_n => rst_sys, echo => echo,
              trig => trig, obstacle => obstacle);
 
  u_drop : entity work.drop_detect
    generic map (DROP_CYCLES => DROP_CYCLES, ACTIVE => DROP_LEVEL)
    port map (clk => clk50, rst_n => rst_sys, drop_in => drop_in, dropped => drop_sw);
 
  u_adxl : entity work.adxl345_spi
    port map (clk => clk50, rst_n => rst_sys,
              cs_n => gs_cs_n, sclk => gs_sclk, mosi => gs_sdi, miso => gs_sdo,
              x => ax, y => ay, z => az, valid => a_valid, id_ok => a_id_ok);

  u_acc : entity work.accel_drop
    port map (clk => clk50, rst_n => rst_sys, valid => a_valid, id_ok => a_id_ok,
              clear => rec_clean, x => ax, y => ay, z => az, dropped => drop_acc);

  dropped <= drop_sw or drop_acc;   -- either sensor triggers DROP
  led_id  <= a_id_ok;

  u_fsm : entity work.stick_fsm
    generic map (MSG_CYCLES => MSG_CYCLES)
    port map (clk => clk50, rst_n => rst_sys, sw_on => sw_clean,
              recover => rec_clean, obstacle => obstacle, dropped => dropped,
              msg => msg, vib => vib, led_obs => led_obs_i,
              drop_active => drop_active);
 
  u_buz : entity work.buzzer_pattern
    generic map (STEP_CYCLES => STEP_CYCLES, TONE_HALF => TONE_HALF,
                 ACTIVE_BUZZER => ACTIVE_BUZZER)
    port map (clk => clk50, rst_n => rst_sys, enable => drop_active,
              buzzer => buz, blink => blink);
 
  buzzer   <= buz;
  led_drop <= blink and drop_active;

  led_obs      <= led_obs_i;
  led_obs_ext  <= led_obs_i;
  led_drop_ext <= blink and drop_active;
 
  u_seg : entity work.seg7_display
    port map (msg => msg, hex0 => hex0, hex1 => hex1, hex2 => hex2,
              hex3 => hex3, hex4 => hex4, hex5 => hex5);
end architecture;