
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_nec_decoder is
end tb_nec_decoder;

architecture Behavioral of tb_nec_decoder is

    constant CLK_PERIOD : time := 10 ns;

    signal clk         : STD_LOGIC := '0';
    signal rst         : STD_LOGIC := '1';
    signal enable      : STD_LOGIC := '0';
    signal ir_rx       : STD_LOGIC := '1';

    signal address     : STD_LOGIC_VECTOR(7 downto 0);
    signal command     : STD_LOGIC_VECTOR(7 downto 0);

    signal frame_valid : STD_LOGIC;
    signal busy        : STD_LOGIC;
    signal frame_error : STD_LOGIC;

    signal valid_count : integer := 0;
    signal error_count : integer := 0;

    signal test_id : integer := 0;
    signal done    : boolean := false;

    --------------------------------------------------
    -- Thu tuc phat khung NEC 32 bit
    --------------------------------------------------

    procedure send_nec(
        signal ir : out STD_LOGIC;
        constant data : in STD_LOGIC_VECTOR(31 downto 0)
    ) is
    begin

        -- Leader LOW: 9 ms
        ir <= '0';
        wait for 9 ms;

        -- Leader HIGH: 4.5 ms
        ir <= '1';
        wait for 4500 us;

        -- Truyen 32 bit, LSB truoc
        for i in 0 to 31 loop

            ir <= '0';
            wait for 562500 ns;

            ir <= '1';

            if data(i) = '0' then
                wait for 562500 ns;
            else
                wait for 1687500 ns;
            end if;

        end loop;

        -- Xung ket thuc
        ir <= '0';
        wait for 562500 ns;

        ir <= '1';

        wait for 15 ms;

    end procedure;

    --------------------------------------------------
    -- Thu tuc phat khung Repeat
    --------------------------------------------------

    procedure send_repeat(
        signal ir : out STD_LOGIC
    ) is
    begin

        ir <= '0';
        wait for 9 ms;

        ir <= '1';
        wait for 2250 us;

        ir <= '0';
        wait for 562500 ns;

        ir <= '1';
        wait for 15 ms;

    end procedure;

begin

    --------------------------------------------------
    -- Khoi can kiem tra
    --------------------------------------------------

    DUT : entity work.nec_decoder

        port map (
            clk         => clk,
            rst         => rst,
            enable      => enable,
            ir_rx       => ir_rx,

            address     => address,
            command     => command,

            frame_valid => frame_valid,
            busy        => busy,
            frame_error => frame_error
        );

    --------------------------------------------------
    -- Clock 100 MHz
    --------------------------------------------------

    clk_process : process
    begin

        while not done loop

            clk <= '0';
            wait for CLK_PERIOD / 2;

            clk <= '1';
            wait for CLK_PERIOD / 2;

        end loop;

        wait;

    end process;

    --------------------------------------------------
    -- Dem so khung VALID va ERROR
    --------------------------------------------------

    monitor_process : process(clk)
    begin

        if rising_edge(clk) then

            if rst = '1' then

                valid_count <= 0;
                error_count <= 0;

            else

                if frame_valid = '1' then
                    valid_count <= valid_count + 1;
                end if;

                if frame_error = '1' then
                    error_count <= error_count + 1;
                end if;

            end if;

        end if;

    end process;

    --------------------------------------------------
    -- Chuong trinh kiem thu
    --------------------------------------------------

    stimulus : process
    begin

        -- Reset ban dau
        rst <= '1';
        enable <= '0';
        ir_rx <= '1';

        wait for 100 ns;

        rst <= '0';
        enable <= '1';

        wait for 1 ms;

        ----------------------------------------------
        -- TEST 1: ADDRESS 00, COMMAND 5E
        ----------------------------------------------

        test_id <= 1;

        send_nec(ir_rx, x"A15EFF00");

        assert address = x"00" and
               command = x"5E" and
               valid_count = 1 and
               error_count = 0
            report "TEST 1 FAILED"
            severity failure;

        report "TEST 1 PASS: ADDRESS=00 COMMAND=5E";

        ----------------------------------------------
        -- TEST 2: ADDRESS 12, COMMAND 34
        ----------------------------------------------

        test_id <= 2;

        send_nec(ir_rx, x"CB34ED12");

        assert address = x"12" and
               command = x"34" and
               valid_count = 2 and
               error_count = 0
            report "TEST 2 FAILED"
            severity failure;

        report "TEST 2 PASS: ADDRESS=12 COMMAND=34";

        ----------------------------------------------
        -- TEST 3: ADDRESS 56, COMMAND 78
        ----------------------------------------------

        test_id <= 3;

        send_nec(ir_rx, x"8778A956");

        assert address = x"56" and
               command = x"78" and
               valid_count = 3 and
               error_count = 0
            report "TEST 3 FAILED"
            severity failure;

        report "TEST 3 PASS: ADDRESS=56 COMMAND=78";

        ----------------------------------------------
        -- TEST 4: Sai byte dao COMMAND
        ----------------------------------------------

        test_id <= 4;

        send_nec(ir_rx, x"0034ED12");

        assert valid_count = 3 and
               error_count = 1 and
               address = x"56" and
               command = x"78"
            report "TEST 4 FAILED"
            severity failure;

        report "TEST 4 PASS: INVALID FRAME DETECTED";

        ----------------------------------------------
        -- TEST 5: Xung nhieu ngan 5 us
        ----------------------------------------------

        test_id <= 5;

        ir_rx <= '0';
        wait for 5 us;

        ir_rx <= '1';
        wait for 20 us;

        assert busy = '0' and
               valid_count = 3 and
               error_count = 1
            report "TEST 5 FAILED"
            severity failure;

        report "TEST 5 PASS: GLITCH FILTER";

        wait for 10 ms;

        ----------------------------------------------
        -- TEST 6: Khung Repeat
        ----------------------------------------------

        test_id <= 6;

        send_repeat(ir_rx);

        assert valid_count = 3 and
               error_count = 1 and
               busy = '0'
            report "TEST 6 FAILED"
            severity failure;

        report "TEST 6 PASS: REPEAT IGNORED";

        ----------------------------------------------
        -- TEST 7: Khung bi gian doan
        ----------------------------------------------

        test_id <= 7;

        ir_rx <= '0';
        wait for 9 ms;

        ir_rx <= '1';
        wait for 4500 us;

        -- Xung bit LOW qua dai
        ir_rx <= '0';
        wait for 2 ms;

        ir_rx <= '1';
        wait for 15 ms;

        assert error_count = 2 and
               valid_count = 3 and
               busy = '0'
            report "TEST 7 FAILED"
            severity failure;

        report "TEST 7 PASS: TIMEOUT";

        ----------------------------------------------
        -- TEST 8: Nhan khung dung sau loi
        ----------------------------------------------

        test_id <= 8;

        send_nec(ir_rx, x"E718FF00");

        assert address = x"00" and
               command = x"18" and
               valid_count = 4 and
               error_count = 2
            report "TEST 8 FAILED"
            severity failure;

        report "TEST 8 PASS: RECOVERY";

        ----------------------------------------------
        -- Ket thuc mo phong
        ----------------------------------------------

        report "================================";
        report "ALL 8 NEC TESTS PASSED";
        report "================================";

        done <= true;

        wait;

    end process;

end Behavioral;
