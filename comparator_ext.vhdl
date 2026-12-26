entity comparator_ext is
    port ( A : in  bit_vector(15 downto 0);
           B : in  bit_vector(15 downto 0);
           G : out bit;
           E : out bit;
           L : out bit);
end comparator_ext;

architecture Wiring of comparator_ext is
    signal xorred : bit_vector(15 downto 0) := (others => '0');
    signal greater: bit_vector(15 downto 0) := (others => '0');
    signal lesser : bit_vector(15 downto 0) := (others => '0');
    signal equal  : bit_vector(15 downto 0) := (others => '0');
begin
    xorred  <= A xor B;
    greater <= xorred and A;
    lesser  <= xorred and B;
    equal   <= not xorred;

    G <= greater(15)
      or (equal(15) and greater(14))
      or (equal(15) and equal(14) and greater(13))
      or (equal(15) and equal(14) and equal(13) and greater(12))
      or (equal(15) and equal(14) and equal(13) and equal(12) and greater(11))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and greater(10))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and greater(9))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and greater(8))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and greater(7))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and greater(6))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and greater(5))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and greater(4))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and greater(3))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and greater(2))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and equal(2) and greater(1))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and equal(2) and equal(1) and greater(0));

    L <= lesser(15)
      or (equal(15) and lesser(14))
      or (equal(15) and equal(14) and lesser(13))
      or (equal(15) and equal(14) and equal(13) and lesser(12))
      or (equal(15) and equal(14) and equal(13) and equal(12) and lesser(11))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and lesser(10))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and lesser(9))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and lesser(8))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and lesser(7))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and lesser(6))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and lesser(5))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and lesser(4))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and lesser(3))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and lesser(2))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and equal(2) and lesser(1))
      or (equal(15) and equal(14) and equal(13) and equal(12) and equal(11) and equal(10) and equal(9) and equal(8) and equal(7) and equal(6) and equal(5) and equal(4) and equal(3) and equal(2) and equal(1) and lesser(0));

    E <= equal(15) and equal(14) and equal(13) and equal(12)
     and equal(11) and equal(10) and equal(9)  and equal(8)
     and equal(7)  and equal(6)  and equal(5)  and equal(4)
     and equal(3)  and equal(2)  and equal(1)  and equal(0);
end Wiring;
