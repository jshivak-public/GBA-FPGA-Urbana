library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library xpm;
use xpm.vcomponents.all;

entity SyncRamDualByteEnable is
   generic 
   (
      is_simu     : std_logic;
      is_cyclone5 : std_logic := '0';
      BYTE_WIDTH  : natural := 8;
      ADDR_WIDTH  : natural := 6;
      BYTES       : natural := 4
   );
   port 
   (
      clk        : in std_logic;
      
      addr_a     : in natural range 0 to 2**ADDR_WIDTH - 1;
      datain_a0  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_a1  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_a2  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_a3  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      dataout_a  : out std_logic_vector((BYTES*BYTE_WIDTH-1) downto 0);
      we_a       : in std_logic := '1';
      be_a       : in  std_logic_vector (BYTES - 1 downto 0);
		            
      addr_b     : in natural range 0 to 2**ADDR_WIDTH - 1;
      datain_b0  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_b1  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_b2  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      datain_b3  : in std_logic_vector((BYTE_WIDTH-1) downto 0);
      dataout_b  : out std_logic_vector((BYTES*BYTE_WIDTH-1) downto 0);
      we_b       : in std_logic := '1';
      be_b       : in  std_logic_vector (BYTES - 1 downto 0)
   );
end;

architecture rtl of SyncRamDualByteEnable is

    constant WORD_WIDTH : natural := BYTES*BYTE_WIDTH;
    constant RAM_DEPTH : natural := 2**ADDR_WIDTH;

    signal data_a,data_b : std_logic_vector(WORD_WIDTH-1 downto 0);
    signal addr_a_slv,addr_b_slv : std_logic_vector(ADDR_WIDTH-1 downto 0);
    signal write_a,write_b : std_logic_vector(BYTES-1 downto 0);

begin

    assert BYTES = 4 and BYTE_WIDTH = 8
        report "Unsupported RAM configuration"
        severity failure;

    data_a <= datain_a3 & datain_a2 & datain_a1 & datain_a0;
    data_b <= datain_b3 & datain_b2 & datain_b1 & datain_b0;

    addr_a_slv <= std_logic_vector(to_unsigned(addr_a,ADDR_WIDTH));
    addr_b_slv <= std_logic_vector(to_unsigned(addr_b,ADDR_WIDTH));

    write_a <= be_a when we_a = '1' else (others => '0');
    write_b <= be_b when we_b = '1' else (others => '0');

    ram0 : xpm_memory_tdpram
    generic map(
        ADDR_WIDTH_A => ADDR_WIDTH,
        ADDR_WIDTH_B => ADDR_WIDTH,
        MEMORY_SIZE => RAM_DEPTH*WORD_WIDTH,
        MEMORY_PRIMITIVE => "block",
        CLOCKING_MODE => "common_clock",

        WRITE_DATA_WIDTH_A => WORD_WIDTH,
        WRITE_DATA_WIDTH_B => WORD_WIDTH,
        READ_DATA_WIDTH_A => WORD_WIDTH,
        READ_DATA_WIDTH_B => WORD_WIDTH,
        BYTE_WRITE_WIDTH_A => BYTE_WIDTH,
        BYTE_WRITE_WIDTH_B => BYTE_WIDTH,

        READ_LATENCY_A => 1,
        READ_LATENCY_B => 1,
        WRITE_MODE_A => "write_first",
        WRITE_MODE_B => "write_first",

        MEMORY_INIT_FILE => "none",
        MEMORY_INIT_PARAM => "0",
        USE_MEM_INIT => 1,
        ECC_MODE => "no_ecc",
        WAKEUP_TIME => "disable_sleep"
    )
    port map(
        clka => clk,
        clkb => clk,
        addra => addr_a_slv,
        addrb => addr_b_slv,
        dina => data_a,
        dinb => data_b,
        douta => dataout_a,
        doutb => dataout_b,
        wea => write_a,
        web => write_b,
        ena => '1',
        enb => '1',
        regcea => '1',
        regceb => '1',
        rsta => '0',
        rstb => '0',
        sleep => '0',

        injectsbiterra => '0',
        injectsbiterrb => '0',
        injectdbiterra => '0',
        injectdbiterrb => '0',
        sbiterra => open,
        sbiterrb => open,
        dbiterra => open,
        dbiterrb => open
    );

end rtl;