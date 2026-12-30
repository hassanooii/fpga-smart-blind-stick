-- HC-SR04 controller: 10 us trigger, echo pulse-width measurement,
-- obstacle flag with 2-sample filtering (no flicker).
-- 1 cm of distance = ~58.3 us of echo = 2915 cycles at 50 MHz.
library ieee;
use ieee.std_logic_1164.all;

entity ultrasonic is
  generic (
    CYCLES_PER_CM  : positive := 2915;
    TRIG_CYCLES    : positive := 500;        -- 10 us at 50 MHz
    PERIOD_CYCLES  : positive := 3_000_000;  -- 60 ms between measurements
    THRESH_CM      : positive := 50;         -- obstacle if closer than this
    MAX_CM         : positive := 400
  );
  port (
    clk      : in  std_logic;
    rst_n    : in  std_logic;                -- synchronous active low
    echo     : in  std_logic;                -- through voltage divider!
    trig     : out std_logic;
    obstacle : out std_logic
  );
end entity;

architecture rtl of ultrasonic is
  constant THRESH_CYC : integer := THRESH_CM * CYCLES_PER_CM;
  constant MAX_ECHO   : integer := MAX_CM * CYCLES_PER_CM;

  signal echo_m, echo_s, echo_p : std_logic := '0';
  signal cnt       : integer range 0 to PERIOD_CYCLES - 1 := 0;
  signal echo_cnt  : integer range 0 to MAX_ECHO := 0;
  signal got_echo  : std_logic := '0';
  signal near_cnt  : integer range 0 to 2 := 0;
  signal far_cnt   : integer range 0 to 2 := 0;
  signal obs_r     : std_logic := '0';
  signal trig_r    : std_logic := '0';
begin
  trig     <= trig_r;
  obstacle <= obs_r;

  process (clk)
    variable sample_valid : boolean;
    variable sample_near  : boolean;
  begin
    if rising_edge(clk) then
      echo_m <= echo;
      echo_s <= echo_m;
      echo_p <= echo_s;

      if rst_n = '0' then
        cnt <= 0; echo_cnt <= 0; got_echo <= '0';
        near_cnt <= 0; far_cnt <= 0; obs_r <= '0'; trig_r <= '0';
      else
        sample_valid := false;
        sample_near  := false;

        -- measurement period counter
        if cnt = PERIOD_CYCLES - 1 then
          cnt <= 0;
          if got_echo = '0' then            -- no echo at all => nothing close
            sample_valid := true;
            sample_near  := false;
          end if;
          got_echo <= '0';
        else
          cnt <= cnt + 1;
        end if;

        -- 10 us trigger pulse at the start of every period
        if cnt < TRIG_CYCLES then
          trig_r <= '1';
        else
          trig_r <= '0';
        end if;

        -- echo pulse width measurement
        if echo_s = '1' then
          if echo_cnt < MAX_ECHO then
            echo_cnt <= echo_cnt + 1;
          end if;
        elsif echo_p = '1' then             -- falling edge: pulse finished
          got_echo     <= '1';
          sample_valid := true;
          sample_near  := (echo_cnt > 0) and (echo_cnt < THRESH_CYC);
          echo_cnt     <= 0;
        end if;

        -- filter: need 2 consecutive samples to change the obstacle flag
        if sample_valid then
          if sample_near then
            far_cnt <= 0;
            if near_cnt < 2 then near_cnt <= near_cnt + 1; end if;
            if near_cnt >= 1 then obs_r <= '1'; end if;
          else
            near_cnt <= 0;
            if far_cnt < 2 then far_cnt <= far_cnt + 1; end if;
            if far_cnt >= 1 then obs_r <= '0'; end if;
          end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
