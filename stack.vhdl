entity stack is
    port ( CLK  : in  bit;
           RST  : in  bit;
           PUSH : in  bit;
           POP  : in  bit;
           SWP2 : in  bit;
           ROT2 : in  bit;
           DIN  : in  bit_vector(7 downto 0);
           T0   : out bit_vector(7 downto 0);
           T1   : out bit_vector(7 downto 0);
           T2   : out bit_vector(7 downto 0);
           T3   : out bit_vector(7 downto 0);
           T4   : out bit_vector(7 downto 0);
           T5   : out bit_vector(7 downto 0);
           SP   : out bit_vector(7 downto 0));
end stack;

architecture Wiring of stack is
    component gpr
        port ( PL  : in  bit_vector(7 downto 0);
               CLK : in  bit;
               -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
               FLG : in  bit_vector(7 downto 0);
               DAT : out bit_vector(7 downto 0));
    end component;

    component ram_opt
        port ( ADR : in  bit_vector(7 downto 0);
               PL  : in  bit_vector(7 downto 0);
               CLK : in  bit;
               -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
               FLG : in  bit_vector(7 downto 0);
               DAT : out bit_vector(7 downto 0));
    end component;

    constant sp_sub6 : bit_vector(7 downto 0) := "00000110";
    constant sp_sub7 : bit_vector(7 downto 0) := "00000111";

    signal sp_in       : bit_vector(7 downto 0) := (others => '0');
    signal sp_out      : bit_vector(7 downto 0) := (others => '0');
    signal sp_flg      : bit_vector(7 downto 0) := (others => '0');

    signal t0_in       : bit_vector(7 downto 0) := (others => '0');
    signal t1_in       : bit_vector(7 downto 0) := (others => '0');
    signal t2_in       : bit_vector(7 downto 0) := (others => '0');
    signal t3_in       : bit_vector(7 downto 0) := (others => '0');
    signal t4_in       : bit_vector(7 downto 0) := (others => '0');
    signal t5_in       : bit_vector(7 downto 0) := (others => '0');

    signal t0_out      : bit_vector(7 downto 0) := (others => '0');
    signal t1_out      : bit_vector(7 downto 0) := (others => '0');
    signal t2_out      : bit_vector(7 downto 0) := (others => '0');
    signal t3_out      : bit_vector(7 downto 0) := (others => '0');
    signal t4_out      : bit_vector(7 downto 0) := (others => '0');
    signal t5_out      : bit_vector(7 downto 0) := (others => '0');

    signal cache_flg   : bit_vector(7 downto 0) := (others => '0');

    signal sp_m6       : bit_vector(7 downto 0) := (others => '0');
    signal sp_m7       : bit_vector(7 downto 0) := (others => '0');
    signal borrow_m6   : bit_vector(8 downto 0) := (others => '0');
    signal borrow_m7   : bit_vector(8 downto 0) := (others => '0');

    signal ram_adr     : bit_vector(7 downto 0) := (others => '0');
    signal ram_pl      : bit_vector(7 downto 0) := (others => '0');
    signal ram_flg     : bit_vector(7 downto 0) := (others => '0');
    signal ram_dat     : bit_vector(7 downto 0) := (others => '0');
begin
    ---
    --- Stack Pointer
    ---
    sp_flg(0) <= RST;
    sp_flg(1) <= POP;
    sp_flg(2) <= PUSH;
    sp_flg(3) <= '0';
    sp_flg(4) <= '0';
    sp_flg(5) <= '0';
    sp_flg(6) <= '0';
    sp_flg(7) <= '1';

    sp_reg : gpr port map ( PL  => sp_in,
                            CLK => CLK,
                            FLG => sp_flg,
                            DAT => sp_out );

    ---
    --- Cache Registers
    ---
    cache_flg(0) <= RST;
    cache_flg(1) <= '0';
    cache_flg(2) <= '0';
    cache_flg(3) <= '0';
    cache_flg(4) <= '0';
    cache_flg(5) <= '0';
    cache_flg(6) <= PUSH or POP or SWP2 or ROT2;
    cache_flg(7) <= '1';

    cache_gen : for i in 0 to 7 generate
        t0_in(i) <= (PUSH and DIN(i))
                  or (POP and t1_out(i))
                  or (SWP2 and t2_out(i))
                  or (ROT2 and t4_out(i));

        t1_in(i) <= (PUSH and t0_out(i))
                  or (POP and t2_out(i))
                  or (SWP2 and t3_out(i))
                  or (ROT2 and t5_out(i));

        t2_in(i) <= (PUSH and t1_out(i))
                  or (POP and t3_out(i))
                  or (SWP2 and t0_out(i))
                  or (ROT2 and t0_out(i));

        t3_in(i) <= (PUSH and t2_out(i))
                  or (POP and t4_out(i))
                  or (SWP2 and t1_out(i))
                  or (ROT2 and t1_out(i));

        t4_in(i) <= (PUSH and t3_out(i))
                  or (POP and t5_out(i))
                  or (SWP2 and t4_out(i))
                  or (ROT2 and t2_out(i));

        t5_in(i) <= (PUSH and t4_out(i))
                  or (POP and ram_dat(i))
                  or (SWP2 and t5_out(i))
                  or (ROT2 and t3_out(i));
    end generate cache_gen;

    top0 : gpr port map ( PL  => t0_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t0_out );

    top1 : gpr port map ( PL  => t1_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t1_out );

    top2 : gpr port map ( PL  => t2_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t2_out );

    top3 : gpr port map ( PL  => t3_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t3_out );

    top4 : gpr port map ( PL  => t4_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t4_out );

    top5 : gpr port map ( PL  => t5_in,
                          CLK => CLK,
                          FLG => cache_flg,
                          DAT => t5_out );

    ---
    --- Backing RAM Address Generation
    ---
    borrow_m6(0) <= '0';
    borrow_m7(0) <= '0';

    sp_m6_gen : for i in 0 to 7 generate
        sp_m6(i) <= sp_out(i) xor sp_sub6(i) xor borrow_m6(i);

        borrow_m6(i + 1) <= ((not sp_out(i)) and sp_sub6(i))
                          or (not (sp_out(i) xor sp_sub6(i)) and borrow_m6(i));

        sp_m7(i) <= sp_out(i) xor sp_sub7(i) xor borrow_m7(i);

        borrow_m7(i + 1) <= ((not sp_out(i)) and sp_sub7(i))
                          or (not (sp_out(i) xor sp_sub7(i)) and borrow_m7(i));
    end generate sp_m6_gen;

    ram_adr_gen : for i in 0 to 7 generate
        ram_adr(i) <= (PUSH and sp_m6(i))
                    or (POP and sp_m7(i));
    end generate ram_adr_gen;

    ---
    --- Backing RAM
    ---
    ram_pl <= t5_out;

    ram_flg(0) <= '0';
    ram_flg(1) <= '0';
    ram_flg(2) <= '0';
    ram_flg(3) <= '0';
    ram_flg(4) <= '0';
    ram_flg(5) <= '0';
    ram_flg(6) <= PUSH;
    ram_flg(7) <= POP;

    ram0 : ram_opt port map ( ADR => ram_adr,
                              PL  => ram_pl,
                              CLK => CLK,
                              FLG => ram_flg,
                              DAT => ram_dat );

    ---
    --- Outputs
    ---
    T0 <= t0_out;
    T1 <= t1_out;
    T2 <= t2_out;
    T3 <= t3_out;
    T4 <= t4_out;
    T5 <= t5_out;
    SP <= sp_out;
end Wiring;
