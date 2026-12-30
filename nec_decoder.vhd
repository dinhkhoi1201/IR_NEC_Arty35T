
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity nec_decoder is
    Port (
        clk         : in  STD_LOGIC;
        rst         : in  STD_LOGIC;
        enable      : in  STD_LOGIC;
        ir_rx       : in  STD_LOGIC;

        address     : out STD_LOGIC_VECTOR(7 downto 0);
        command     : out STD_LOGIC_VECTOR(7 downto 0);

        frame_valid : out STD_LOGIC;
        busy        : out STD_LOGIC;
        frame_error : out STD_LOGIC
    );
end nec_decoder;

architecture Behavioral of nec_decoder is

    -- FSM gom 8 trang thai
    type state_type is (
        IDLE,
        LEADER_LOW,
        LEADER_HIGH,
        BIT_LOW,
        BIT_HIGH,
        STOP_LOW,
        REPEAT_LOW,
        RECOVER
    );

    signal state : state_type := IDLE;

    -- Dong bo tin hieu IR
    signal ir_meta : STD_LOGIC := '1';
    signal ir_sync : STD_LOGIC := '1';

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of ir_meta : signal is "TRUE";
    attribute ASYNC_REG of ir_sync : signal is "TRUE";

    -- Bo loc nhieu 10 us tai clock 100 MHz
    constant FILTER_CYCLES : integer := 1000;

    signal ir_filtered : STD_LOGIC := '1';
    signal ir_prev     : STD_LOGIC := '1';

    signal filter_count :
        integer range 0 to FILTER_CYCLES := 0;

    -- Nguong thoi gian NEC tai 100 MHz
    constant LEADER_LOW_MIN  : integer := 800000;
    constant LEADER_LOW_MAX  : integer := 1000000;

    constant LEADER_HIGH_MIN : integer := 400000;
    constant LEADER_HIGH_MAX : integer := 500000;

    constant REPEAT_MIN      : integer := 190000;
    constant REPEAT_MAX      : integer := 270000;

    constant BIT_LOW_MIN     : integer := 40000;
    constant BIT_LOW_MAX     : integer := 80000;

    constant BIT_0_MIN       : integer := 35000;
    constant BIT_0_MAX       : integer := 90000;

    constant BIT_1_MIN       : integer := 120000;
    constant BIT_1_MAX       : integer := 200000;

    -- Thoi gian phuc hoi 5 ms
    constant RECOVER_CYCLES  : integer := 500000;

    signal counter :
        integer range 0 to 1000000 := 0;

    signal bit_count :
        integer range 0 to 31 := 0;

    signal shift_reg :
        STD_LOGIC_VECTOR(31 downto 0)
        := (others => '0');

    signal address_reg :
        STD_LOGIC_VECTOR(7 downto 0)
        := (others => '0');

    signal command_reg :
        STD_LOGIC_VECTOR(7 downto 0)
        := (others => '0');

    signal valid_reg : STD_LOGIC := '0';
    signal error_reg : STD_LOGIC := '0';

begin

    -- Gan tin hieu dau ra
    address     <= address_reg;
    command     <= command_reg;
    frame_valid <= valid_reg;
    frame_error <= error_reg;

    busy <= '0' when state = IDLE else '1';

    ----------------------------------------------------
    -- KHOI DONG BO VA LOC NHIEU
    ----------------------------------------------------

    process(clk)
    begin
        if rising_edge(clk) then

            if rst = '1' then

                ir_meta     <= '1';
                ir_sync     <= '1';
                ir_filtered <= '1';
                ir_prev     <= '1';

                filter_count <= 0;

            else

                ir_meta <= ir_rx;
                ir_sync <= ir_meta;

                ir_prev <= ir_filtered;

                if ir_sync = ir_filtered then

                    filter_count <= 0;

                elsif filter_count = FILTER_CYCLES - 1 then

                    ir_filtered <= ir_sync;
                    filter_count <= 0;

                else

                    filter_count <= filter_count + 1;

                end if;

            end if;

        end if;
    end process;

    ----------------------------------------------------
    -- KHOI FSM GIAI MA NEC
    ----------------------------------------------------

    process(clk)

        variable bit_value : STD_LOGIC;
        variable bit_ok    : boolean;

        variable shifted :
            STD_LOGIC_VECTOR(31 downto 0);

    begin

        if rising_edge(clk) then

            if rst = '1' then

                state <= IDLE;

                counter   <= 0;
                bit_count <= 0;

                shift_reg   <= (others => '0');
                address_reg <= (others => '0');
                command_reg <= (others => '0');

                valid_reg <= '0';
                error_reg <= '0';

            else

                -- Co VALID va ERROR dai 1 chu ky clock
                valid_reg <= '0';
                error_reg <= '0';

                if enable = '0' then

                    state <= IDLE;

                    counter   <= 0;
                    bit_count <= 0;

                    shift_reg <= (others => '0');

                else

                    case state is

                        --------------------------------
                        -- 1. Cho tin hieu IR
                        --------------------------------

                        when IDLE =>

                            counter <= 0;

                            if ir_prev = '1' and
                               ir_filtered = '0' then

                                state <= LEADER_LOW;

                            end if;

                        --------------------------------
                        -- 2. Kiem tra leader LOW 9 ms
                        --------------------------------

                        when LEADER_LOW =>

                            if ir_prev = '0' and
                               ir_filtered = '1' then

                                counter <= 0;

                                if counter >= LEADER_LOW_MIN
                                   and counter <= LEADER_LOW_MAX then

                                    state <= LEADER_HIGH;

                                else

                                    state <= IDLE;

                                end if;

                            elsif counter >= LEADER_LOW_MAX then

                                state <= RECOVER;
                                counter <= 0;

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 3. Kiem tra leader HIGH
                        --------------------------------

                        when LEADER_HIGH =>

                            if ir_prev = '1' and
                               ir_filtered = '0' then

                                counter <= 0;

                                -- Khung NEC binh thuong
                                if counter >= LEADER_HIGH_MIN
                                   and counter <= LEADER_HIGH_MAX then

                                    state <= BIT_LOW;

                                    bit_count <= 0;
                                    shift_reg <= (others => '0');

                                -- Khung Repeat
                                elsif counter >= REPEAT_MIN
                                   and counter <= REPEAT_MAX then

                                    state <= REPEAT_LOW;

                                else

                                    state <= RECOVER;

                                end if;

                            elsif counter >= LEADER_HIGH_MAX then

                                state <= RECOVER;
                                counter <= 0;

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 4. Kiem tra xung LOW cua bit
                        --------------------------------

                        when BIT_LOW =>

                            if ir_prev = '0' and
                               ir_filtered = '1' then

                                counter <= 0;

                                if counter >= BIT_LOW_MIN
                                   and counter <= BIT_LOW_MAX then

                                    state <= BIT_HIGH;

                                else

                                    state <= RECOVER;
                                    error_reg <= '1';

                                end if;

                            elsif counter >= BIT_LOW_MAX then

                                state <= RECOVER;
                                counter <= 0;
                                error_reg <= '1';

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 5. Xac dinh bit 0 hoac bit 1
                        --------------------------------

                        when BIT_HIGH =>

                            if ir_prev = '1' and
                               ir_filtered = '0' then

                                bit_ok := true;

                                if counter >= BIT_0_MIN
                                   and counter <= BIT_0_MAX then

                                    bit_value := '0';

                                elsif counter >= BIT_1_MIN
                                   and counter <= BIT_1_MAX then

                                    bit_value := '1';

                                else

                                    bit_value := '0';
                                    bit_ok := false;

                                end if;

                                counter <= 0;

                                if bit_ok then

                                    -- NEC truyen LSB truoc
                                    shifted :=
                                        bit_value &
                                        shift_reg(31 downto 1);

                                    shift_reg <= shifted;

                                    if bit_count = 31 then

                                        state <= STOP_LOW;

                                    else

                                        bit_count <= bit_count + 1;

                                        state <= BIT_LOW;

                                    end if;

                                else

                                    state <= RECOVER;
                                    error_reg <= '1';

                                end if;

                            elsif counter >= BIT_1_MAX then

                                state <= RECOVER;
                                counter <= 0;
                                error_reg <= '1';

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 6. Kiem tra xung ket thuc
                        --------------------------------

                        when STOP_LOW =>

                            if ir_prev = '0' and
                               ir_filtered = '1' then

                                counter   <= 0;
                                bit_count <= 0;

                                if counter >= BIT_LOW_MIN
                                   and counter <= BIT_LOW_MAX then

                                    -- Kiem tra ADDRESS dao
                                    -- Va COMMAND dao

                                    if shift_reg(15 downto 8) =
                                       not shift_reg(7 downto 0)
                                       and
                                       shift_reg(31 downto 24) =
                                       not shift_reg(23 downto 16) then

                                        -- Tach rieng dia chi
                                        address_reg <=
                                            shift_reg(7 downto 0);

                                        -- Tach rieng ma lenh
                                        command_reg <=
                                            shift_reg(23 downto 16);

                                        valid_reg <= '1';

                                        state <= IDLE;

                                    else

                                        error_reg <= '1';
                                        state <= RECOVER;

                                    end if;

                                else

                                    error_reg <= '1';
                                    state <= RECOVER;

                                end if;

                            elsif counter >= BIT_LOW_MAX then

                                error_reg <= '1';
                                state <= RECOVER;
                                counter <= 0;

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 7. Xu ly khung Repeat
                        --------------------------------

                        when REPEAT_LOW =>

                            if ir_prev = '0' and
                               ir_filtered = '1' then

                                counter <= 0;

                                if counter >= BIT_LOW_MIN
                                   and counter <= BIT_LOW_MAX then

                                    state <= IDLE;

                                else

                                    state <= RECOVER;

                                end if;

                            elsif counter >= BIT_LOW_MAX then

                                state <= RECOVER;
                                counter <= 0;

                            else

                                counter <= counter + 1;

                            end if;

                        --------------------------------
                        -- 8. Phuc hoi sau loi
                        --------------------------------

                        when RECOVER =>

                            bit_count <= 0;

                            if ir_filtered = '1' then

                                if counter >= RECOVER_CYCLES - 1 then

                                    state <= IDLE;
                                    counter <= 0;

                                else

                                    counter <= counter + 1;

                                end if;

                            else

                                counter <= 0;

                            end if;

                    end case;

                end if;

            end if;

        end if;

    end process;

end Behavioral;
