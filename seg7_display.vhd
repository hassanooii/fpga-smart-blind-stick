-- Shows the current message on HEX5..HEX0 (HEX5 = leftmost)
library ieee;
use ieee.std_logic_1164.all;
use work.stick_pkg.all;

entity seg7_display is
  port (
    msg  : in  msg_t;
    hex0, hex1, hex2, hex3, hex4, hex5 : out std_logic_vector(6 downto 0)
  );
end entity;

architecture rtl of seg7_display is
begin
  process (msg)
    variable s : string(1 to 6);
  begin
    case msg is
      when M_ON    => s := "    ON";
      when M_OFF   => s := "   OFF";
      when M_SAFE  => s := "  SAFE";
      when M_ALERT => s := " ALERT";
      when M_DROP  => s := "  DROP";
      when others  => s := "      ";
    end case;
    hex5 <= char_to_seg(s(1));
    hex4 <= char_to_seg(s(2));
    hex3 <= char_to_seg(s(3));
    hex2 <= char_to_seg(s(4));
    hex1 <= char_to_seg(s(5));
    hex0 <= char_to_seg(s(6));
  end process;
end architecture;
