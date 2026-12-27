-- Simulation-only stand-in for ram_ext_opt: same behaviour, but the memory is a
-- variable, so GHDL does not create a driver for every bit of 64 KiB.
architecture Fast of ram_ext_opt is
    type mem_t is array (0 to 65535) of bit_vector(7 downto 0);
    function to_int(v : bit_vector) return natural is
        variable r : natural := 0;
    begin
        for i in v'range loop r := r * 2 + bit'pos(v(i)); end loop;
        return r;
    end function;
begin
    process(CLK)
        variable a   : natural;
        variable cur : natural;
        variable mem : mem_t := (others => x"00");
    begin
        if CLK'event and CLK = '1' then
            if FLG(7) = '1' then DAT <= mem(to_int(ADR)); else DAT <= x"00"; end if;
        elsif CLK'event and CLK = '0' then
            a := to_int(ADR);
            cur := to_int(mem(a));
            if    FLG(0) = '1' then mem(a) := x"00";
            elsif FLG(6) = '1' then mem(a) := PL;
            elsif FLG(5) = '1' then mem(a) := not mem(a);
            elsif FLG(4) = '1' then mem(a) := '0' & mem(a)(7 downto 1);
            elsif FLG(3) = '1' then mem(a) := mem(a)(6 downto 0) & '0';
            elsif FLG(2) = '1' or FLG(1) = '1' then
                if FLG(2) = '1' then cur := (cur + 1) mod 256; else cur := (cur + 255) mod 256; end if;
                for i in 0 to 7 loop mem(a)(i) := bit'val((cur / 2 ** i) mod 2); end loop;
            end if;
        end if;
    end process;
end Fast;
