library ieee;
use ieee.std_logic_1164.all;

entity SyncRamDualNotPow2 is
   generic 
   (
      DATA_WIDTH : natural;
      DATA_COUNT : natural
   );
   port 
   (
      clk        : in std_logic;
      
      addr_a     : in natural range 0 to DATA_COUNT - 1;
      datain_a   : in std_logic_vector((DATA_WIDTH-1) downto 0);
      dataout_a  : out std_logic_vector((DATA_WIDTH -1) downto 0);
      we_a       : in std_logic := '1';
      re_a       : in std_logic := '1';
                 
      addr_b     : in natural range 0 to DATA_COUNT - 1;
      datain_b   : in std_logic_vector((DATA_WIDTH-1) downto 0);
      dataout_b  : out std_logic_vector((DATA_WIDTH -1) downto 0);
      we_b       : in std_logic := '1';
      re_b       : in std_logic := '1'
   );
end;

architecture rtl of SyncRamDualNotPow2 is

    function calc_width(n : natural) return natural is
        variable width : natural := 1;
    begin
        while 2**width < n loop
            width := width + 1;
        end loop;
        return width;
    end function;

    constant ADDR_WIDTH : natural := calc_width(DATA_COUNT);

begin

    ram0 : entity work.SyncRamDual
    generic map(
        DATA_WIDTH => DATA_WIDTH,
        ADDR_WIDTH => ADDR_WIDTH
    )
    port map(
        clk       => clk,

        addr_a    => addr_a,
        datain_a  => datain_a,
        dataout_a => dataout_a,
        we_a      => we_a,
        re_a      => re_a,

        addr_b    => addr_b,
        datain_b  => datain_b,
        dataout_b => dataout_b,
        we_b      => we_b,
        re_b      => re_b
    );

end rtl;