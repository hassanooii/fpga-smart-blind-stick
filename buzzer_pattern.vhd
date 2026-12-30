-- Warning pattern generator: short-short-long beeps (2 kHz tone) + LED blink.
-- Pattern step = 100 ms, 16 steps (1.6 s): 1010 1110 0000 0000
library ieee;
use ieee.std_logic_1164.all;
 
entity buzzer_pattern is
  generic (
    STEP_CYCLES : positive := 5_000_000;     -- 100 ms
    TONE_HALF   : positive := 12_500;        -- 2 kHz tone (passive buzzer)
    ACTIVE_BUZZER : boolean := true          -- true = active buzzer (DC on/off)
  );
  port (
    clk    : in  std_logic;
    rst_n  : in  std_logic;
    enable : in  std_logic;
    buzzer : out std_logic;
    blink  : out std_logic
  );
end entity;
 
architecture rtl of buzzer_pattern is
  constant PATTERN : std_logic_vector(0 to 15) := "1010111000000000";
  signal step_cnt : integer range 0 to STEP_CYCLES - 1 := 0;
  signal idx      : integer range 0 to 15 := 0;
  signal tone_cnt : integer range 0 to TONE_HALF - 1 := 0;
  signal tone     : std_logic := '0';
  signal buz_r    : std_logic := '0';
  signal blink_r  : std_logic := '0';
begin
  buzzer <= buz_r;
  blink  <= blink_r;
 
  process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        step_cnt <= 0; idx <= 0; tone_cnt <= 0; tone <= '0';
        buz_r <= '0'; blink_r <= '0';
      else
        -- tone generator
        if tone_cnt = TONE_HALF - 1 then
          tone_cnt <= 0;
          tone <= not tone;
        else
          tone_cnt <= tone_cnt + 1;
        end if;
 
        -- pattern step timer
        if step_cnt = STEP_CYCLES - 1 then
          step_cnt <= 0;
          if idx = 15 then idx <= 0; else idx <= idx + 1; end if;
        else
          step_cnt <= step_cnt + 1;
        end if;
 
        -- outputs
        if enable = '1' and PATTERN(idx) = '1' then
          if ACTIVE_BUZZER then buz_r <= '1'; else buz_r <= tone; end if;
        else
          buz_r <= '0';
        end if;
 
        if (idx / 4) mod 2 = 0 then blink_r <= '1'; else blink_r <= '0'; end if;
      end if;
    end if;
  end process;
end architecture;
 