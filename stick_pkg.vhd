-- Package: display messages + 7-segment character decoder (active-low, DE10-Lite)
library ieee;
use ieee.std_logic_1164.all;

package stick_pkg is
  type msg_t is (M_BLANK, M_ON, M_OFF, M_SAFE, M_ALERT, M_DROP);
  function char_to_seg(c : character) return std_logic_vector;
end package;

package body stick_pkg is
  -- result bit order: (6 downto 0) = g f e d c b a, ACTIVE LOW (0 = segment ON)
  function char_to_seg(c : character) return std_logic_vector is
    variable s : std_logic_vector(6 downto 0);
  begin
    case c is
      when 'A'    => s := "1110111";
      when 'L'    => s := "0111000";
      when 'E'    => s := "1111001";
      when 'R'    => s := "1010000";
      when 'T'    => s := "1111000";
      when 'D'    => s := "1011110";
      when 'O'    => s := "0111111";
      when 'P'    => s := "1110011";
      when 'N'    => s := "1010100";
      when 'F'    => s := "1110001";
      when 'S'    => s := "1101101";
      when others => s := "0000000";   -- blank
    end case;
    return not s;
  end function;
end package body;
