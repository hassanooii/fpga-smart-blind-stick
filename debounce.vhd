-- 2-FF synchronizer + debouncer for switches / buttons
library ieee;
use ieee.std_logic_1164.all;

entity debounce is
  generic (CYCLES : positive := 1_000_000);   -- 20 ms at 50 MHz
  port (
    clk   : in  std_logic;
    d_in  : in  std_logic;
    d_out : out std_logic
  );
end entity;

architecture rtl of debounce is
  signal s1, s2 : std_logic := '0';
  signal q      : std_logic := '0';
  signal cnt    : integer range 0 to CYCLES := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      s1 <= d_in;
      s2 <= s1;
      if s2 /= q then
        if cnt >= CYCLES - 1 then
          q   <= s2;
          cnt <= 0;
        else
          cnt <= cnt + 1;
        end if;
      else
        cnt <= 0;
      end if;
    end if;
  end process;
  d_out <= q;
end architecture;
