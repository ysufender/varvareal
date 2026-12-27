entity mul_ext is
    port ( A  : in  bit_vector(15 downto 0);
           B  : in  bit_vector(15 downto 0);
           R  : out bit_vector(15 downto 0);
           C  : out bit);
end mul_ext;

architecture Wiring of mul_ext is
    component addsubber_ext
        port ( A   : in  bit_vector(15 downto 0);
               B   : in  bit_vector(15 downto 0);
               SUB : in  bit;
               CIN : in  bit;
               SUM : out bit_vector(15 downto 0);
               COUT: out bit);
    end component;

    type rows_t is array (15 downto 0) of bit_vector(15 downto 0);
    type sums_t is array (14 downto 0) of bit_vector(15 downto 0);

    signal rows : rows_t;
    signal sums : sums_t;
    signal carry: bit_vector(14 downto 0) := (others => '0');
begin
    b_idx : for i in 0 to 15 generate
        a_idx : for j in 0 to 15 generate
            low : if j < i generate
                rows(i)(j) <= '0';
            end generate low;
            high : if j >= i generate
                rows(i)(j) <= B(i) and A(j - i);
            end generate high;
        end generate a_idx;
    end generate b_idx;

    sums_gen : for i in 1 to 15 generate
        first : if i = 1 generate
            add0 : addsubber_ext port map (A => rows(0), B => rows(1), SUB => '0', CIN => '0',
                                       SUM => sums(0), COUT => carry(0));
        end generate first;
        rest : if i > 1 generate
            addn : addsubber_ext port map (A => sums(i - 2), B => rows(i), SUB => '0', CIN => '0',
                                       SUM => sums(i - 1), COUT => carry(i - 1));
        end generate rest;
    end generate sums_gen;

    R <= sums(14);
    C <= carry(0) or carry(1) or carry(2) or carry(3) or carry(4) or carry(5) or carry(14);
end Wiring;
