-- Drop detector: filters a digital drop/tilt sensor signal.
-- An integrator counts up while the sensor shows the "fallen" level and down
-- otherwise. dropped=1 only after DROP_CYCLES of continuous "fallen" and
-- returns to 0 after the same time of "upright". Walking jitter is ignored.
library ieee;
use ieee.std_logic_1164.all;

entity drop_detect is
  generic (
    DROP_CYCLES : positive  := 40_000_000;   -- 0.8 s at 50 MHz
    ACTIVE      : std_logic := '1'           -- sensor level when stick is fallen
  );
  port (
    clk     : in  std_logic;
    rst_n   : in  std_logic;
    drop_in : in  std_logic;
    dropped : out std_logic
  );
end entity;

architecture rtl of drop_detect is
  signal s1, s2 : std_logic := '0';
  signal cnt    : integer range 0 to DROP_CYCLES := 0;
  signal d_r    : std_logic := '0';
begin
  dropped <= d_r;
  process (clk)
  begin
    if rising_edge(clk) then
      s1 <= drop_in;
      s2 <= s1;
      if rst_n = '0' then
        cnt <= 0;
        d_r <= '0';
      else
        if s2 = ACTIVE then
          if cnt < DROP_CYCLES then cnt <= cnt + 1; end if;
        else
          if cnt > 0 then cnt <= cnt - 1; end if;
        end if;
        if cnt = DROP_CYCLES then
          d_r <= '1';
        elsif cnt = 0 then
          d_r <= '0';
        end if;
      end if;
    end if;
  end process;
end architecture;
