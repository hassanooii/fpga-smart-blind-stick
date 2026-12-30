-- Main control FSM of the Smart Blind Stick
-- Priority: OFF > DROP > ALERT > NORMAL
library ieee;
use ieee.std_logic_1164.all;
use work.stick_pkg.all;

entity stick_fsm is
  generic (MSG_CYCLES : positive := 100_000_000);  -- "ON"/"OFF" shown 2 s
  port (
    clk, rst_n  : in  std_logic;
    sw_on       : in  std_logic;     -- ON/OFF switch (clean)
    recover     : in  std_logic;     -- recovery/reset button, 1 = pressed (clean)
    obstacle    : in  std_logic;
    dropped     : in  std_logic;
    msg         : out msg_t;
    vib         : out std_logic;
    led_obs     : out std_logic;
    drop_active : out std_logic
  );
end entity;

architecture rtl of stick_fsm is
  type state_t is (S_OFF, S_ON_MSG, S_NORMAL, S_ALERT, S_DROP, S_OFF_MSG);
  signal state : state_t := S_OFF;
  signal timer : integer range 0 to MSG_CYCLES := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= S_OFF;
        timer <= 0;
      else
        case state is
          when S_OFF =>
            timer <= 0;
            if sw_on = '1' then state <= S_ON_MSG; end if;

          when S_ON_MSG =>
            if sw_on = '0' then
              state <= S_OFF_MSG; timer <= 0;
            elsif timer >= MSG_CYCLES - 1 then
              state <= S_NORMAL; timer <= 0;
            else
              timer <= timer + 1;
            end if;

          when S_OFF_MSG =>
            if timer >= MSG_CYCLES - 1 then
              state <= S_OFF; timer <= 0;
            else
              timer <= timer + 1;
            end if;

          when S_NORMAL =>
            if sw_on = '0' then
              state <= S_OFF_MSG; timer <= 0;
            elsif dropped = '1' then
              state <= S_DROP;
            elsif obstacle = '1' then
              state <= S_ALERT;
            end if;

          when S_ALERT =>
            if sw_on = '0' then
              state <= S_OFF_MSG; timer <= 0;
            elsif dropped = '1' then
              state <= S_DROP;
            elsif obstacle = '0' then
              state <= S_NORMAL;
            end if;

          when S_DROP =>
            if sw_on = '0' then
              state <= S_OFF_MSG; timer <= 0;
            elsif recover = '1' and dropped = '0' then  -- recovered + button
              state <= S_NORMAL;
            end if;
        end case;
      end if;
    end if;
  end process;

  -- outputs
  msg <= M_BLANK when state = S_OFF     else
         M_ON    when state = S_ON_MSG  else
         M_SAFE  when state = S_NORMAL  else
         M_ALERT when state = S_ALERT   else
         M_DROP  when state = S_DROP    else
         M_OFF;

  vib         <= '1' when state = S_ALERT else '0';
  led_obs     <= '1' when state = S_ALERT else '0';
  drop_active <= '1' when state = S_DROP  else '0';
end architecture;
