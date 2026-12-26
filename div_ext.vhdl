entity divider_ext is
    port ( A : in  bit_vector(15 downto 0);
           B : in  bit_vector(15 downto 0);
           Q : out bit_vector(15 downto 0));
end divider_ext;

architecture Wiring of divider_ext is
    type rem_arr_t is array (0 to 16) of bit_vector(16 downto 0);

    signal rem_stage : rem_arr_t := (others => (others => '0'));
    signal quotient  : bit_vector(15 downto 0) := (others => '0');
    signal divisor   : bit_vector(16 downto 0) := (others => '0');
    signal div_zero  : bit := '0';
begin
    rem_stage(0) <= (others => '0');
    divisor      <= '0' & B;

    div_zero <= not (   B(15) or B(14) or B(13) or B(12)
                     or B(11) or B(10) or B(9)  or B(8)
                     or B(7)  or B(6)  or B(5)  or B(4)
                     or B(3)  or B(2)  or B(1)  or B(0));

    div_gen : for i in 0 to 15 generate
        signal shifted : bit_vector(16 downto 0);
        signal diff    : bit_vector(16 downto 0);
        signal borrow  : bit_vector(17 downto 0);
    begin
        shifted <= rem_stage(i)(15 downto 0) & A(15 - i);
        borrow(0) <= '0';

        sub_gen : for j in 0 to 16 generate
            diff(j) <= shifted(j) xor divisor(j) xor borrow(j);

            borrow(j + 1) <= ((not shifted(j)) and divisor(j))
                           or (not (shifted(j) xor divisor(j)) and borrow(j));

            rem_stage(i + 1)(j) <= (diff(j) and not borrow(17))
                                 or (shifted(j) and borrow(17));
        end generate sub_gen;

        quotient(15 - i) <= not borrow(17) and not div_zero;
    end generate div_gen;

    Q <= quotient;
end Wiring;
