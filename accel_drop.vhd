-- Drop detector using the accelerometer.
-- Free-fall: |x|+|y|+|z| below FF_THRESH (128 = 0.5 g) for FF_SAMPLES readings in a row.
-- The DROP flag is latched and is cleared by the recovery button only when the stick
-- is no longer in free-fall. Nothing is detected until the sensor ID was read OK.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity accel_drop is
  generic (
    FF_THRESH  : positive := 128;
    FF_SAMPLES : positive := 8;      -- 8 x 10 ms = 80 ms
    WARMUP     : positive := 20      -- ignore the first readings
  );
  port (
    clk, rst_n : in  std_logic;
    valid, id_ok, clear : in std_logic;
    x, y, z    : in  signed(15 downto 0);
    dropped    : out std_logic
  );
end entity;

architecture rtl of accel_drop is
  signal ff_cnt : integer range 0 to FF_SAMPLES := 0;
  signal warm   : integer range 0 to WARMUP := 0;
  signal latch  : std_logic := '0';
begin
  dropped <= latch;

  process (clk)
    variable norm : integer;
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        ff_cnt <= 0; warm <= 0; latch <= '0';
      else
        if clear = '1' and ff_cnt < FF_SAMPLES then
          latch <= '0';
        end if;

        if valid = '1' and id_ok = '1' then
          if warm < WARMUP then
            warm <= warm + 1;
            ff_cnt <= 0;
          else
            norm := abs(to_integer(x)) + abs(to_integer(y)) + abs(to_integer(z));
            if norm < FF_THRESH then
              if ff_cnt < FF_SAMPLES then ff_cnt <= ff_cnt + 1; end if;
              if ff_cnt = FF_SAMPLES - 1 then latch <= '1'; end if;
            else
              ff_cnt <= 0;
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
