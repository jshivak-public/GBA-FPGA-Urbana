library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library xpm;
use xpm.vcomponents.all;

entity SyncRamDual is
   generic 
   (
      DATA_WIDTH : natural := 8;
      ADDR_WIDTH : natural := 6
   );
   port 
   (
      clk        : in std_logic;
      
      addr_a     : in natural range 0 to 2**ADDR_WIDTH - 1;
      datain_a   : in std_logic_vector((DATA_WIDTH-1) downto 0);
      dataout_a  : out std_logic_vector((DATA_WIDTH -1) downto 0);
      we_a       : in std_logic := '1';
      re_a       : in std_logic := '1';
                 
      addr_b     : in natural range 0 to 2**ADDR_WIDTH - 1;
      datain_b   : in std_logic_vector((DATA_WIDTH-1) downto 0);
      dataout_b  : out std_logic_vector((DATA_WIDTH -1) downto 0);
      we_b       : in std_logic := '1';
      re_b       : in std_logic := '1'
   );
end;

architecture rtl of SyncRamDual is

    signal addr_a_slv,addr_b_slv : std_logic_vector(ADDR_WIDTH-1 downto 0);
    signal write_a,write_b : std_logic_vector(0 downto 0);
    signal enable_a,enable_b : std_logic;

    signal q_a,q_b : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal hold_a,hold_b : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal re_a_d,re_b_d : std_logic := '0';

begin

    addr_a_slv <= std_logic_vector(to_unsigned(addr_a,ADDR_WIDTH));
    addr_b_slv <= std_logic_vector(to_unsigned(addr_b,ADDR_WIDTH));

    write_a(0) <= '0' when we_b = '1' and addr_a = addr_b else we_a;
    write_b(0) <= we_b;

    enable_a <= re_a or write_a(0);
    enable_b <= re_b or write_b(0);

    process(clk)
    begin
        if rising_edge(clk) then
            re_a_d <= re_a;
            re_b_d <= re_b;

            if re_a_d = '1' then
                hold_a <= q_a;
            end if;

            if re_b_d = '1' then
                hold_b <= q_b;
            end if;
        end if;
    end process;

    dataout_a <= q_a when re_a_d = '1' else hold_a;
    dataout_b <= q_b when re_b_d = '1' else hold_b;

    ram0 : xpm_memory_tdpram
    generic map(
        ADDR_WIDTH_A => ADDR_WIDTH,
        ADDR_WIDTH_B => ADDR_WIDTH,
        MEMORY_SIZE => (2**ADDR_WIDTH)*DATA_WIDTH,
        MEMORY_PRIMITIVE => "block",
        CLOCKING_MODE => "common_clock",

        WRITE_DATA_WIDTH_A => DATA_WIDTH,
        WRITE_DATA_WIDTH_B => DATA_WIDTH,
        READ_DATA_WIDTH_A => DATA_WIDTH,
        READ_DATA_WIDTH_B => DATA_WIDTH,
        BYTE_WRITE_WIDTH_A => DATA_WIDTH,
        BYTE_WRITE_WIDTH_B => DATA_WIDTH,

        READ_LATENCY_A => 1,
        READ_LATENCY_B => 1,
        WRITE_MODE_A => "read_first",
        WRITE_MODE_B => "read_first",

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
        dina => datain_a,
        dinb => datain_b,
        douta => q_a,
        doutb => q_b,
        wea => write_a,
        web => write_b,
        ena => enable_a,
        enb => enable_b,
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