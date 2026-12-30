
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ir_nec_ip_v1_0_S00_AXI is

    generic (
        C_S_AXI_DATA_WIDTH : integer := 32;
        C_S_AXI_ADDR_WIDTH : integer := 4
    );

    port (
        -- IR receiver
        IR_RX : in std_logic;

        -- AXI clock and reset
        S_AXI_ACLK    : in std_logic;
        S_AXI_ARESETN : in std_logic;

        -- Write address
        S_AXI_AWADDR  : in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        S_AXI_AWPROT  : in std_logic_vector(2 downto 0);
        S_AXI_AWVALID : in std_logic;
        S_AXI_AWREADY : out std_logic;

        -- Write data
        S_AXI_WDATA   : in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        S_AXI_WSTRB   : in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
        S_AXI_WVALID  : in std_logic;
        S_AXI_WREADY  : out std_logic;

        -- Write response
        S_AXI_BRESP  : out std_logic_vector(1 downto 0);
        S_AXI_BVALID : out std_logic;
        S_AXI_BREADY : in std_logic;

        -- Read address
        S_AXI_ARADDR  : in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        S_AXI_ARPROT  : in std_logic_vector(2 downto 0);
        S_AXI_ARVALID : in std_logic;
        S_AXI_ARREADY : out std_logic;

        -- Read data
        S_AXI_RDATA  : out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        S_AXI_RRESP  : out std_logic_vector(1 downto 0);
        S_AXI_RVALID : out std_logic;
        S_AXI_RREADY : in std_logic
    );

end ir_nec_ip_v1_0_S00_AXI;


architecture arch_imp of ir_nec_ip_v1_0_S00_AXI is

    constant ADDR_LSB : integer :=
        (C_S_AXI_DATA_WIDTH/32) + 1;

    ----------------------------------------------------
    -- AXI WRITE SIGNALS
    ----------------------------------------------------

    signal aw_hold : std_logic := '0';
    signal w_hold  : std_logic := '0';

    signal awaddr_hold :
        std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0)
        := (others => '0');

    signal wdata_hold :
        std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0)
        := (others => '0');

    signal wstrb_hold :
        std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0)
        := (others => '0');

    signal bvalid_reg : std_logic := '0';

    ----------------------------------------------------
    -- AXI READ SIGNALS
    ----------------------------------------------------

    signal rvalid_reg : std_logic := '0';

    signal rdata_reg :
        std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0)
        := (others => '0');

    ----------------------------------------------------
    -- NEC REGISTERS
    ----------------------------------------------------

    -- CTRL: offset 0x00
    signal slv_reg0 :
        std_logic_vector(31 downto 0) := (others => '0');

    -- STATUS: offset 0x04
    signal slv_reg1 :
        std_logic_vector(31 downto 0) := (others => '0');

    -- ADDRESS: offset 0x08
    signal slv_reg2 :
        std_logic_vector(31 downto 0) := (others => '0');

    -- COMMAND: offset 0x0C
    signal slv_reg3 :
        std_logic_vector(31 downto 0) := (others => '0');

    -- Clear status pulse
    signal clear_status : std_logic := '0';

    ----------------------------------------------------
    -- NEC DECODER SIGNALS
    ----------------------------------------------------

    -- Reset trung gian cho NEC decoder
    signal dec_rst : std_logic;

    signal dec_address : std_logic_vector(7 downto 0);
    signal dec_command : std_logic_vector(7 downto 0);

    signal dec_valid : std_logic;
    signal dec_busy  : std_logic;
    signal dec_error : std_logic;

begin

    ----------------------------------------------------
    -- RESET CONNECTION
    ----------------------------------------------------

    -- AXI reset active LOW
    -- NEC decoder reset active HIGH
    dec_rst <= not S_AXI_ARESETN;

    ----------------------------------------------------
    -- AXI OUTPUT CONNECTIONS
    ----------------------------------------------------

    S_AXI_AWREADY <= '1'
        when aw_hold = '0' and bvalid_reg = '0'
        and S_AXI_ARESETN = '1'
        else '0';

    S_AXI_WREADY <= '1'
        when w_hold = '0' and bvalid_reg = '0'
        and S_AXI_ARESETN = '1'
        else '0';

    S_AXI_BVALID <= bvalid_reg;
    S_AXI_BRESP  <= "00";

    S_AXI_ARREADY <= '1'
        when rvalid_reg = '0' and S_AXI_ARESETN = '1'
        else '0';

    S_AXI_RVALID <= rvalid_reg;
    S_AXI_RDATA  <= rdata_reg;
    S_AXI_RRESP  <= "00";

    ----------------------------------------------------
    -- NEC DECODER INSTANCE
    ----------------------------------------------------

    u_nec_decoder : entity work.nec_decoder

        port map (
            clk         => S_AXI_ACLK,
            rst         => dec_rst,
            enable      => slv_reg0(0),
            ir_rx       => IR_RX,

            address     => dec_address,
            command     => dec_command,

            frame_valid => dec_valid,
            busy        => dec_busy,
            frame_error => dec_error
        );

    ----------------------------------------------------
    -- AXI WRITE PROCESS
    ----------------------------------------------------

    process(S_AXI_ACLK)
    begin

        if rising_edge(S_AXI_ACLK) then

            if S_AXI_ARESETN = '0' then

                aw_hold <= '0';
                w_hold  <= '0';

                awaddr_hold <= (others => '0');
                wdata_hold  <= (others => '0');
                wstrb_hold  <= (others => '0');

                bvalid_reg <= '0';

                slv_reg0 <= (others => '0');

                clear_status <= '0';

            else

                clear_status <= '0';

                -- Capture write address
                if S_AXI_AWVALID = '1' and
                   aw_hold = '0' and
                   bvalid_reg = '0' then

                    awaddr_hold <= S_AXI_AWADDR;
                    aw_hold <= '1';

                end if;

                -- Capture write data
                if S_AXI_WVALID = '1' and
                   w_hold = '0' and
                   bvalid_reg = '0' then

                    wdata_hold <= S_AXI_WDATA;
                    wstrb_hold <= S_AXI_WSTRB;
                    w_hold <= '1';

                end if;

                -- Write response handshake
                if bvalid_reg = '1' then

                    if S_AXI_BREADY = '1' then

                        bvalid_reg <= '0';

                    end if;

                -- Both address and data received
                elsif aw_hold = '1' and w_hold = '1' then

                    case awaddr_hold(
                        ADDR_LSB+1 downto ADDR_LSB
                    ) is

                        -- CTRL register: offset 0x00
                        when "00" =>

                            if wstrb_hold(0) = '1' then

                                -- Bit 0: Enable decoder
                                slv_reg0(0) <= wdata_hold(0);

                                -- Bit 1: Clear STATUS flags
                                if wdata_hold(1) = '1' then

                                    clear_status <= '1';

                                end if;

                            end if;

                        -- Other registers are read-only
                        when others =>

                            null;

                    end case;

                    aw_hold <= '0';
                    w_hold  <= '0';

                    bvalid_reg <= '1';

                end if;

            end if;

        end if;

    end process;

    ----------------------------------------------------
    -- NEC STATUS AND DATA REGISTERS
    ----------------------------------------------------

    process(S_AXI_ACLK)
    begin

        if rising_edge(S_AXI_ACLK) then

            if S_AXI_ARESETN = '0' then

                slv_reg1 <= (others => '0');
                slv_reg2 <= (others => '0');
                slv_reg3 <= (others => '0');

            else

                -- STATUS bit 1: decoder busy
                slv_reg1(1) <= dec_busy;

                -- STATUS bit 2: repeat reserved
                slv_reg1(2) <= '0';

                -- Clear sticky status flags
                if clear_status = '1' then

                    slv_reg1(0) <= '0';
                    slv_reg1(3) <= '0';

                end if;

                -- Valid NEC frame received
                if dec_valid = '1' then

                    -- STATUS bit 0: VALID
                    slv_reg1(0) <= '1';

                    -- Save ADDRESS
                    slv_reg2 <= x"000000" & dec_address;

                    -- Save COMMAND
                    slv_reg3 <= x"000000" & dec_command;

                end if;

                -- Invalid frame detected
                if dec_error = '1' then

                    -- STATUS bit 3: ERROR
                    slv_reg1(3) <= '1';

                end if;

            end if;

        end if;

    end process;

    ----------------------------------------------------
    -- AXI READ PROCESS
    ----------------------------------------------------

    process(S_AXI_ACLK)
    begin

        if rising_edge(S_AXI_ACLK) then

            if S_AXI_ARESETN = '0' then

                rvalid_reg <= '0';
                rdata_reg <= (others => '0');

            else

                if rvalid_reg = '1' then

                    if S_AXI_RREADY = '1' then

                        rvalid_reg <= '0';

                    end if;

                elsif S_AXI_ARVALID = '1' then

                    case S_AXI_ARADDR(
                        ADDR_LSB+1 downto ADDR_LSB
                    ) is

                        -- CTRL: 0x00
                        when "00" =>

                            rdata_reg <= std_logic_vector(
                                resize(
                                    unsigned(slv_reg0),
                                    C_S_AXI_DATA_WIDTH
                                )
                            );

                        -- STATUS: 0x04
                        when "01" =>

                            rdata_reg <= std_logic_vector(
                                resize(
                                    unsigned(slv_reg1),
                                    C_S_AXI_DATA_WIDTH
                                )
                            );

                        -- ADDRESS: 0x08
                        when "10" =>

                            rdata_reg <= std_logic_vector(
                                resize(
                                    unsigned(slv_reg2),
                                    C_S_AXI_DATA_WIDTH
                                )
                            );

                        -- COMMAND: 0x0C
                        when "11" =>

                            rdata_reg <= std_logic_vector(
                                resize(
                                    unsigned(slv_reg3),
                                    C_S_AXI_DATA_WIDTH
                                )
                            );

                        when others =>

                            rdata_reg <= (others => '0');

                    end case;

                    rvalid_reg <= '1';

                end if;

            end if;

        end if;

    end process;

end arch_imp;
