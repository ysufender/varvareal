entity alu_ext is
    port ( A    : in  bit_vector(15 downto 0);
           B    : in  bit_vector(15 downto 0);
    -- SHF (11), XOR (10), OR (9), AND (8), EQU (7), NEQ (6), GT (5), LT (4), Add (3), Sub (2), Mul (1), Div (0)
           OP   : in  bit_vector(11 downto 0);
           MODF : in  bit_vector(2 downto 0);
           SFLG : out bit_vector(3 downto 0);
           RES  : out bit_vector(15 downto 0));
end alu_ext;

architecture Wiring of alu_ext is
    signal addsub_res   : bit_vector(15 downto 0);
    signal addsub_carry : bit;

    signal and_res      : bit_vector(15 downto 0);
    signal or_res       : bit_vector(15 downto 0);
    signal xor_res      : bit_vector(15 downto 0);

    signal compare_g    : bit;
    signal compare_e    : bit;
    signal compare_l    : bit;
    signal compare_res  : bit_vector(15 downto 0);

    signal mul_res      : bit_vector(15 downto 0);
    signal mul_carry    : bit;

    signal div_res      : bit_vector(15 downto 0);
    signal shf_res      : bit_vector(15 downto 0);
begin

    --
    -- Arithmetic
    --

    addsub_unit : entity work.addsubber_ext
        port map ( A    => A,
                   B    => B,
                   SUB  => OP(2),
                   CIN  => '0',
                   SUM  => addsub_res,
                   COUT => addsub_carry);

    mul_unit : entity work.mul_ext
        port map ( A => A,
                   B => B,
                   R => mul_res,
                   C => mul_carry);

    div_unit : entity work.divider_ext
        port map ( A => A,
                   B => B,
                   Q => div_res);

    --
    -- Logic
    --

    and_res <= A and B;
    or_res  <= A or B;
    xor_res <= A xor B;

    --
    -- Comparison
    --

    compare_unit : entity work.comparator_ext
        port map ( A => A,
                   B => B,
                   G => compare_g,
                   E => compare_e,
                   L => compare_l);

    compare_res(0) <= (OP(7) and compare_e)
                    or (OP(6) and not compare_e)
                    or (OP(5) and compare_g)
                    or (OP(4) and compare_l);

    compare_res(15 downto 1) <= (others => '0');

    --
    -- Shift
    --

    shf_unit : entity work.shf_ext
        port map ( A   => A,
                   B   => B(7 downto 0),
                   RES => shf_res);

    --
    -- Result
    --

    result_gen : for i in 0 to 15 generate
        RES(i) <= (shf_res(i)      and OP(11))
                or (xor_res(i)      and OP(10))
                or (or_res(i)       and OP(9))
                or (and_res(i)      and OP(8))
                or (compare_res(i))
                or (addsub_res(i)   and (OP(3) or OP(2)))
                or (mul_res(i)      and OP(1))
                or (div_res(i)      and OP(0));
    end generate result_gen;

    --
    -- Status
    --

    SFLG(3) <= (addsub_carry and (OP(3) or OP(2)))
             or (mul_carry and OP(1));

    SFLG(2 downto 0) <= (others => '0');

end Wiring;
