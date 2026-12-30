-- Testbench for the Smart Blind Stick (blind_stick_top)
-- All slow timing generics are shrunk so the whole scenario fits in ~1 ms of simulation.
-- The testbench checks the 7-segment output with asserts and prints PASS/FAIL messages.
library ieee;
use ieee.std_logic_1164.all;
use work.stick_pkg.all;

entity tb_blind_stick is
end entity;

architecture sim of tb_blind_stick is
  constant CLK_P : time := 20 ns;               -- 50 MHz

  -- shrunk generics (real values in comments)
  constant MSG_C   : positive := 200;           -- 100_000_000 (2 s)
  constant DEB_C   : positive := 20;            -- 1_000_000   (20 ms)
  constant DROP_C  : positive := 100;           -- 100_000
  constant CPCM    : positive := 10;            -- 2915 cycles per cm
  constant TRIG_C  : positive := 5;             -- 500
  constant US_PER  : positive := 3000;          -- 3_000_000
  constant THRESH  : positive := 50;            -- 50 cm
  constant STEP_C  : positive := 100;           -- 5_000_000
  constant TONE_H  : positive := 10;            -- 12_500

  signal clk        : std_logic := '0';
  signal done       : std_logic := '0';
  signal rst_n      : std_logic := '0';
  signal rst_ext_n  : std_logic := '1';
  signal recover_n  : std_logic := '1';
  signal touch_in   : std_logic := '0';
  signal sw_on      : std_logic := '0';
  signal btn_ext_n  : std_logic := '1';
  signal echo       : std_logic := '0';
  signal drop_in    : std_logic := '1';         -- '1' = upright (DROP_LEVEL = '0')
  signal gs_sdo     : std_logic := '0';
  signal trig, vib, buzzer, led_obs, led_drop : std_logic;
  signal hex0, hex1, hex2, hex3, hex4, hex5   : std_logic_vector(6 downto 0);
  signal gs_cs_n, gs_sclk, gs_sdi, led_id, led_obs_ext, led_drop_ext : std_logic;

  signal dist_cm : integer := 0;                -- simulated obstacle distance (0 = nothing)

  function seg6(s : string(1 to 6)) return std_logic_vector is
    variable r : std_logic_vector(41 downto 0);
  begin
    for i in 1 to 6 loop
      r(48 - 7*i downto 42 - 7*i) := char_to_seg(s(i));
    end loop;
    return r;
  end function;
begin
  ---------------------------------------------------------------- device under test
  uut : entity work.blind_stick_top
    generic map (
      MSG_CYCLES => MSG_C, DEB_CYCLES => DEB_C, DROP_CYCLES => DROP_C,
      CYCLES_PER_CM => CPCM, TRIG_CYCLES => TRIG_C, US_PERIOD => US_PER,
      THRESH_CM => THRESH, STEP_CYCLES => STEP_C, TONE_HALF => TONE_H)
    port map (
      clk50 => clk, rst_n => rst_n, rst_ext_n => rst_ext_n, recover_n => recover_n,
      touch_in => touch_in, sw_on => sw_on, btn_ext_n => btn_ext_n, echo => echo,
      drop_in => drop_in, trig => trig, vib => vib, buzzer => buzzer,
      led_obs => led_obs, led_drop => led_drop,
      hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3, hex4 => hex4, hex5 => hex5,
      gs_cs_n => gs_cs_n, gs_sclk => gs_sclk, gs_sdi => gs_sdi, gs_sdo => gs_sdo,
      led_id => led_id, led_obs_ext => led_obs_ext, led_drop_ext => led_drop_ext);

  ---------------------------------------------------------------- 50 MHz clock
  process
  begin
    while done = '0' loop
      clk <= '0'; wait for CLK_P / 2;
      clk <= '1'; wait for CLK_P / 2;
    end loop;
    wait;
  end process;

  ---------------------------------------------------------------- HC-SR04 model
  -- after each trigger pulse, echo stays high for dist_cm * CPCM clock cycles
  process
  begin
    wait until rising_edge(trig);
    if dist_cm > 0 then
      wait for 20 * CLK_P;
      echo <= '1';
      wait for dist_cm * CPCM * CLK_P;
      echo <= '0';
    end if;
  end process;

  ---------------------------------------------------------------- stimulus + checks
  process
    procedure clks(n : natural) is
    begin
      wait for n * CLK_P;
    end procedure;

    procedure check_msg(s : string(1 to 6); name : string) is
    begin
      assert (hex5 & hex4 & hex3 & hex2 & hex1 & hex0) = seg6(s)
        report "FAIL: display should show [" & s & "] - " & name severity error;
      if (hex5 & hex4 & hex3 & hex2 & hex1 & hex0) = seg6(s) then
        report "PASS: display shows [" & s & "] - " & name severity note;
      end if;
    end procedure;
  begin
    -- 1. reset at start ---------------------------------------------------
    rst_n <= '0'; clks(10);
    rst_n <= '1'; clks(10);
    check_msg("      ", "after reset the system is OFF (blank)");

    -- 2. switch ON with SW0 -----------------------------------------------
    sw_on <= '1'; clks(150);
    check_msg("    ON", "ON message");
    clks(250);
    check_msg("  SAFE", "normal operation");

    -- 3. obstacle detected -> ALERT ---------------------------------------
    dist_cm <= 30;  clks(8000);
    check_msg(" ALERT", "obstacle at 30 cm");
    assert vib = '1' and led_obs = '1' report "FAIL: vib / led_obs should be ON in ALERT" severity error;

    -- 4. obstacle removed -> back to normal -------------------------------
    dist_cm <= 150; clks(8000);
    check_msg("  SAFE", "obstacle removed");
    assert vib = '0' and led_obs = '0' report "FAIL: vib / led_obs should be OFF" severity error;

    -- 5. stick dropped -> DROP (buzzer pattern + blinking LED) ------------
    drop_in <= '0'; clks(300);
    check_msg("  DROP", "stick dropped");
    clks(2000);                                  -- one full buzzer pattern (1600 cycles)

    -- 5b. recovery pressed while still dropped must NOT clear DROP --------
    recover_n <= '0'; clks(60); recover_n <= '1'; clks(100);
    check_msg("  DROP", "recover ignored while stick still fallen");

    -- 5c. stick picked up + recovery button -> back to normal -------------
    drop_in <= '1'; clks(300);
    recover_n <= '0'; clks(60); recover_n <= '1'; clks(100);
    check_msg("  SAFE", "recovered with KEY0");
    assert buzzer = '0' report "FAIL: buzzer should be OFF after recovery" severity error;

    -- 6. second drop recovered with the touch sensor ----------------------
    drop_in <= '0'; clks(300);
    check_msg("  DROP", "second drop");
    drop_in <= '1'; clks(300);
    touch_in <= '1'; clks(60); touch_in <= '0'; clks(100);
    check_msg("  SAFE", "recovered with touch sensor");

    -- 7. priority: DROP beats ALERT ---------------------------------------
    dist_cm <= 30; clks(8000);
    check_msg(" ALERT", "obstacle again");
    drop_in <= '0'; clks(300);
    check_msg("  DROP", "DROP has priority over ALERT");
    drop_in <= '1'; clks(300);
    dist_cm <= 150;
    recover_n <= '0'; clks(60); recover_n <= '1'; clks(8000);
    check_msg("  SAFE", "back to normal");

    -- 8. RESET while running (assignment requirement) ---------------------
    rst_n <= '0'; clks(10);
    check_msg("      ", "reset applied: display cleared");
    rst_n <= '1'; clks(150);
    check_msg("    ON", "after reset the system restarts (SW0 still ON)");
    clks(300);
    check_msg("  SAFE", "continues normally after reset");

    -- 8b. external reset button -------------------------------------------
    rst_ext_n <= '0'; clks(60);
    check_msg("      ", "external reset button");
    rst_ext_n <= '1'; clks(500);
    check_msg("  SAFE", "continues normally after external reset");

    -- 9. external ON/OFF push button toggles OFF, then ON -----------------
    btn_ext_n <= '0'; clks(60); btn_ext_n <= '1'; clks(100);
    check_msg("   OFF", "button press -> OFF message");
    clks(400);
    check_msg("      ", "OFF state (blank)");
    btn_ext_n <= '0'; clks(60); btn_ext_n <= '1'; clks(150);
    check_msg("    ON", "button press -> ON message");
    clks(300);
    check_msg("  SAFE", "normal again");

    -- 10. SW0 down -> OFF, sensors ignored while OFF ----------------------
    sw_on <= '0'; clks(150);
    check_msg("   OFF", "SW0 down -> OFF message");
    clks(300);
    dist_cm <= 30; drop_in <= '0'; clks(8000);
    check_msg("      ", "obstacle/drop ignored while OFF");
    assert vib = '0' and led_obs = '0' and buzzer = '0'
      report "FAIL: outputs must stay OFF when system is OFF" severity error;

    report "=== SIMULATION FINISHED ===" severity note;
    done <= '1';
    wait;
  end process;
end architecture;
