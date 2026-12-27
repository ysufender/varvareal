-- Runs every case in build/isa/cases_<N> in one simulation and prints the final state.
use std.textio.all;

entity isa_tb is
    generic ( CASES : string := "build/isa/cases" );
end isa_tb;

architecture Behavioral of isa_tb is
    constant BUDGET : natural := 500;   -- clock cycles before a case is stopped

    signal clk      : bit := '0';
    signal rst      : bit := '1';
    signal boot_en  : bit := '1';
    signal boot_adr : bit_vector(15 downto 0);
    signal boot_dat : bit_vector(7 downto 0);
begin
    dut : entity work.varvareal port map ( clk, rst, boot_en, boot_adr, boot_dat );

    clk <= not clk after 5 ns;

    main : process
        alias ir  is <<signal .isa_tb.dut.cpu0.ir_out : bit_vector(7 downto 0)>>;
        alias cy  is <<signal .isa_tb.dut.cpu0.cycle : bit_vector(7 downto 0)>>;

        alias madr is <<signal .isa_tb.dut.ram_adr : bit_vector(15 downto 0)>>;
        alias mpl  is <<signal .isa_tb.dut.ram_pl : bit_vector(7 downto 0)>>;
        alias mflg is <<signal .isa_tb.dut.ram_flg : bit_vector(7 downto 0)>>;

        alias wadr is <<signal .isa_tb.dut.cpu0.work_str.ram_adr : bit_vector(7 downto 0)>>;
        alias wpl  is <<signal .isa_tb.dut.cpu0.work_str.ram_pl : bit_vector(7 downto 0)>>;
        alias wflg is <<signal .isa_tb.dut.cpu0.work_str.ram_flg : bit_vector(7 downto 0)>>;
        alias wsp  is <<signal .isa_tb.dut.cpu0.wsp_out : bit_vector(7 downto 0)>>;
        alias w0 is <<signal .isa_tb.dut.cpu0.wst_t0 : bit_vector(7 downto 0)>>;
        alias w1 is <<signal .isa_tb.dut.cpu0.wst_t1 : bit_vector(7 downto 0)>>;
        alias w2 is <<signal .isa_tb.dut.cpu0.wst_t2 : bit_vector(7 downto 0)>>;
        alias w3 is <<signal .isa_tb.dut.cpu0.wst_t3 : bit_vector(7 downto 0)>>;
        alias w4 is <<signal .isa_tb.dut.cpu0.wst_t4 : bit_vector(7 downto 0)>>;
        alias w5 is <<signal .isa_tb.dut.cpu0.wst_t5 : bit_vector(7 downto 0)>>;

        alias radr is <<signal .isa_tb.dut.cpu0.ret_st.ram_adr : bit_vector(7 downto 0)>>;
        alias rpl  is <<signal .isa_tb.dut.cpu0.ret_st.ram_pl : bit_vector(7 downto 0)>>;
        alias rflg is <<signal .isa_tb.dut.cpu0.ret_st.ram_flg : bit_vector(7 downto 0)>>;
        alias rsp  is <<signal .isa_tb.dut.cpu0.rsp_out : bit_vector(7 downto 0)>>;
        alias r0 is <<signal .isa_tb.dut.cpu0.rst_t0 : bit_vector(7 downto 0)>>;
        alias r1 is <<signal .isa_tb.dut.cpu0.rst_t1 : bit_vector(7 downto 0)>>;
        alias r2 is <<signal .isa_tb.dut.cpu0.rst_t2 : bit_vector(7 downto 0)>>;
        alias r3 is <<signal .isa_tb.dut.cpu0.rst_t3 : bit_vector(7 downto 0)>>;
        alias r4 is <<signal .isa_tb.dut.cpu0.rst_t4 : bit_vector(7 downto 0)>>;
        alias r5 is <<signal .isa_tb.dut.cpu0.rst_t5 : bit_vector(7 downto 0)>>;

        type bytes is array (natural range <>) of bit_vector(7 downto 0);
        variable shadow     : bytes(0 to 1023);   -- copy of low main memory
        variable wmem, rmem : bytes(0 to 255);    -- copies of the stack spill RAM
        variable cache      : bytes(0 to 5);

        file f : text;
        variable l, o : line;
        variable id, skip, cycles : integer;
        variable c : character;
        variable b : bit_vector(7 downto 0);
        variable done, first : boolean;

        function to_int(v : bit_vector) return natural is
            variable r : natural := 0;
        begin
            for i in v'range loop r := r * 2 + bit'pos(v(i)); end loop;
            return r;
        end function;

        function nibble(c : character) return natural is
        begin
            if c <= '9' then return character'pos(c) - character'pos('0'); end if;
            return character'pos(c) - character'pos('a') + 10;
        end function;

        procedure dump_stack(sp : bit_vector; spill : bytes; top : bytes) is
            variable n : natural := to_int(sp);
        begin
            write(o, ' '); write(o, n);
            for i in 0 to integer(n) - 1 loop
                write(o, ' ');
                if i + 6 >= n then hwrite(o, top(n - 1 - i)); else hwrite(o, spill(i)); end if;
            end loop;
            write(o, string'(" ;"));
        end procedure;
    begin
        file_open(f, CASES, read_mode);
        while not endfile(f) loop
            readline(f, l);
            read(l, id); read(l, skip); read(l, c);

            wait until falling_edge(clk);
            rst <= '1'; boot_en <= '1';
            for a in 0 to 1023 loop
                read(l, c); b(7 downto 4) := bit_vector'(x"0");
                for k in 0 to 1 loop
                    if k = 1 then read(l, c); end if;
                    for j in 0 to 3 loop
                        b((1 - k) * 4 + j) := bit'val((nibble(c) / 2 ** j) mod 2);
                    end loop;
                end loop;
                shadow(a) := b;
                boot_adr <= bit_vector'(x"0000");
                for j in 0 to 15 loop boot_adr(j) <= bit'val((a / 2 ** j) mod 2); end loop;
                boot_dat <= b;
                wait until falling_edge(clk);
            end loop;
            boot_en <= '0';
            wait until falling_edge(clk);
            wait for 1 ns;
            rst <= '0';

            wmem := (others => x"00"); rmem := (others => x"00");
            done := false; first := true; cycles := 0;
            while not done and cycles < BUDGET loop
                wait until falling_edge(clk);
                cycles := cycles + 1;
                if mflg(6) = '1' and to_int(madr) < 1024 then shadow(to_int(madr)) := mpl; end if;
                if wflg(6) = '1' then wmem(to_int(wadr)) := wpl; end if;
                if rflg(6) = '1' then rmem(to_int(radr)) := rpl; end if;
                if cy = x"01" then
                    if not first and ir = x"00" then
                        if skip = 0 then done := true; else skip := skip - 1; end if;
                    end if;
                    first := false;
                end if;
            end loop;
            wait for 1 ns;

            write(o, string'("R ")); write(o, id);
            if done then write(o, string'(" stop")); else write(o, string'(" timeout")); end if;
            write(o, string'(" ;"));
            cache := (w0, w1, w2, w3, w4, w5); dump_stack(wsp, wmem, cache);
            cache := (r0, r1, r2, r3, r4, r5); dump_stack(rsp, rmem, cache);
            for a in 0 to 15 loop write(o, ' '); hwrite(o, shadow(a)); end loop;
            for a in 320 to 335 loop write(o, ' '); hwrite(o, shadow(a)); end loop;
            for a in 512 to 527 loop write(o, ' '); hwrite(o, shadow(a)); end loop;
            writeline(output, o);
        end loop;
        std.env.finish;
    end process;
end Behavioral;
