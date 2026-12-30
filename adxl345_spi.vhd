library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adxl345_spi is
  generic (
    HALF        : positive := 25;          -- half SPI clock period in cycles (1 MHz @ 50 MHz)
    BOOT_CYCLES : positive := 2_500_000;   -- 50 ms power-up wait
    POLL_CYCLES : positive := 500_000      -- 10 ms between readings (100 Hz)
  );
  port (
    clk, rst_n : in  std_logic;
    cs_n, sclk, mosi : out std_logic;
    miso       : in  std_logic;
    x, y, z    : out signed(15 downto 0);
    valid      : out std_logic;             -- 1-cycle pulse: new x,y,z
    id_ok      : out std_logic              -- 1 when DEVID read back as 0xE5
  );
end entity;

architecture rtl of adxl345_spi is
  type state_t is (P_BOOT, P_LOAD, P_CS_LOW, P_LOW, P_HIGH, P_BYTE, P_CS_HIGH, P_DONE, P_WAIT);
  type rx_t is array (0 to 5) of std_logic_vector(7 downto 0);
  signal st        : state_t := P_BOOT;
  signal step      : integer range 0 to 3 := 0;
  signal tmr       : integer range 0 to 8_388_607 := 0;
  signal b0, b1    : std_logic_vector(7 downto 0) := (others => '0');
  signal nbytes    : integer range 1 to 7 := 2;
  signal byte_idx  : integer range 0 to 6 := 0;
  signal bit_idx   : integer range 0 to 7 := 7;
  signal tx_sh, rx_sh : std_logic_vector(7 downto 0) := (others => '0');
  signal rx        : rx_t := (others => (others => '0'));
  signal miso_m, miso_s : std_logic := '0';
  signal cs_r      : std_logic := '1';
  signal sclk_r    : std_logic := '1';
  signal mosi_r    : std_logic := '0';
  signal x_r, y_r, z_r : signed(15 downto 0) := (others => '0');
  signal valid_r, id_r : std_logic := '0';
begin
  cs_n <= cs_r;  sclk <= sclk_r;  mosi <= mosi_r;
  x <= x_r;  y <= y_r;  z <= z_r;
  valid <= valid_r;  id_ok <= id_r;

  process (clk)
  begin
    if rising_edge(clk) then
      miso_m  <= miso;
      miso_s  <= miso_m;
      valid_r <= '0';

      if rst_n = '0' then
        st <= P_BOOT; step <= 0; tmr <= 0;
        cs_r <= '1'; sclk_r <= '1'; mosi_r <= '0';
        id_r <= '0';
        x_r <= (others => '0'); y_r <= (others => '0'); z_r <= (others => '0');
      else
        case st is
          when P_BOOT =>
            cs_r <= '1'; sclk_r <= '1';
            if tmr = BOOT_CYCLES - 1 then tmr <= 0; st <= P_LOAD;
            else tmr <= tmr + 1; end if;

          when P_LOAD =>
            case step is
              when 0 => b0 <= x"2D"; b1 <= x"08"; nbytes <= 2;   -- POWER_CTL: measure
              when 1 => b0 <= x"31"; b1 <= x"08"; nbytes <= 2;   -- DATA_FORMAT: full res
              when 2 => b0 <= x"80"; b1 <= x"00"; nbytes <= 2;   -- read DEVID
              when others => b0 <= x"F2"; b1 <= x"00"; nbytes <= 7; -- burst read 0x32..0x37
            end case;
            byte_idx <= 0; tmr <= 0; st <= P_CS_LOW;

          when P_CS_LOW =>
            cs_r <= '0'; sclk_r <= '1';
            if tmr = HALF - 1 then
              tmr <= 0; tx_sh <= b0; bit_idx <= 7; st <= P_LOW;
            else tmr <= tmr + 1; end if;

          when P_LOW =>                       -- clock low: change MOSI
            sclk_r <= '0'; mosi_r <= tx_sh(7);
            if tmr = HALF - 1 then tmr <= 0; st <= P_HIGH;
            else tmr <= tmr + 1; end if;

          when P_HIGH =>                      -- clock high: sample MISO at the end
            sclk_r <= '1';
            if tmr = HALF - 1 then
              tmr   <= 0;
              rx_sh <= rx_sh(6 downto 0) & miso_s;
              tx_sh <= tx_sh(6 downto 0) & '0';
              if bit_idx = 0 then st <= P_BYTE;
              else bit_idx <= bit_idx - 1; st <= P_LOW; end if;
            else tmr <= tmr + 1; end if;

          when P_BYTE =>
            if byte_idx >= 1 then rx(byte_idx - 1) <= rx_sh; end if;
            if byte_idx = nbytes - 1 then
              st <= P_CS_HIGH; tmr <= 0;
            else
              byte_idx <= byte_idx + 1;
              if byte_idx = 0 then tx_sh <= b1; else tx_sh <= x"00"; end if;
              bit_idx <= 7; st <= P_LOW;
            end if;

          when P_CS_HIGH =>
            cs_r <= '1'; sclk_r <= '1';
            if tmr = 2 * HALF - 1 then tmr <= 0; st <= P_DONE;
            else tmr <= tmr + 1; end if;

          when P_DONE =>
            case step is
              when 0 => step <= 1; st <= P_LOAD;
              when 1 => step <= 2; st <= P_LOAD;
              when 2 =>
                if rx(0) = x"E5" then id_r <= '1'; else id_r <= '0'; end if;
                step <= 3; st <= P_WAIT;
              when others =>
                x_r <= signed(std_logic_vector'(rx(1) & rx(0)));
                y_r <= signed(std_logic_vector'(rx(3) & rx(2)));
                z_r <= signed(std_logic_vector'(rx(5) & rx(4)));
                valid_r <= '1';
                st <= P_WAIT;
            end case;

          when P_WAIT =>
            if tmr = POLL_CYCLES - 1 then tmr <= 0; st <= P_LOAD;
            else tmr <= tmr + 1; end if;
        end case;
      end if;
    end if;
  end process;
end architecture;