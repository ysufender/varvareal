entity cpu is
    port ( CLK : in  bit;
           RST : in  bit;

           -- Datapath
           DIN : in  bit_vector(7 downto 0);
           DOUT: out bit_vector(23 downto 0);

           -- Request Flags
           -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
           RFLG: out bit_vector(7 downto 0);
           SFLG: out bit_vector(7 downto 0));
end cpu;

architecture Wiring of cpu is
    component gpr
        port ( PL  : in  bit_vector(7 downto 0);
               CLK : in  bit;
               -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
               FLG : in  bit_vector(7 downto 0);
               DAT : out bit_vector(7 downto 0));
    end component;

    component gpr_ext
        port ( PL  : in  bit_vector(15 downto 0);
               CLK : in  bit;
               -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
               FLG : in  bit_vector(7 downto 0);
               DAT : out bit_vector(15 downto 0));

    end component;

    component counter
        port ( RST : in  bit;
               CLK : in  bit;

               CTR : out bit_vector(7 downto 0));
    end component;

    component demux5x32
        port ( DAT   : in  bit_vector(4 downto 0);
               DEMUX : out bit_vector(31 downto 0));
    end component;

    component alu
        port ( A   : in  bit_vector(7 downto 0);
               B   : in  bit_vector(7 downto 0);

               OP  : in  bit_vector(11 downto 0);
               -- Reserved Status Flags
               SFLG: out bit_vector(3 downto 0);
               RES : out bit_vector(7 downto 0));
    end component;

    component alu_ext
        port ( A    : in  bit_vector(15 downto 0);
               B    : in  bit_vector(15 downto 0);
               OP   : in  bit_vector(11 downto 0);
               MODF : in  bit_vector(2 downto 0);
               SFLG : out bit_vector(3 downto 0);
               RES  : out bit_vector(15 downto 0));
    end component;

    component stack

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

    end component;

    constant alu_one  : bit_vector(7 downto 0)   := "00000001";
    constant pc_reset : bit_vector(15 downto 0)  := x"0100";

    function sign_extend8(v : bit_vector(7 downto 0)) return bit_vector is
        variable r : bit_vector(15 downto 0);
    begin
        for i in 0 to 7 loop
            r(i) := v(i);
        end loop;
        for i in 8 to 15 loop
            r(i) := v(7);
        end loop;
        return r;
    end function sign_extend8;

    function increment8(v : bit_vector(7 downto 0)) return bit_vector is
        variable r     : bit_vector(7 downto 0);
        variable carry : bit := '1';
    begin
        for i in 0 to 7 loop
            r(i) := v(i) xor carry;
            carry := v(i) and carry;
        end loop;
        return r;
    end function increment8;

    function increment16(v : bit_vector(15 downto 0)) return bit_vector is
        variable r     : bit_vector(15 downto 0);
        variable carry : bit := '1';
    begin
        for i in 0 to 15 loop
            r(i) := v(i) xor carry;
            carry := v(i) and carry;
        end loop;
        return r;
    end function increment16;

    signal alu_a      : bit_vector(7 downto 0)   := (others => '0');
    signal alu_b      : bit_vector(7 downto 0)   := (others => '0');
    signal alu_op     : bit_vector(11 downto 0)  := (others => '0');
    signal alu_modf   : bit_vector(2 downto 0)   := (others => '0');
    signal alu_sflg   : bit_vector(3 downto 0)   := (others => '0');
    signal alu_res    : bit_vector(7 downto 0)   := (others => '0');

    signal alu_ext_a    : bit_vector(15 downto 0) := (others => '0');
    signal alu_ext_b    : bit_vector(15 downto 0) := (others => '0');
    signal alu_ext_sflg : bit_vector(3 downto 0)  := (others => '0');
    signal alu_ext_res  : bit_vector(15 downto 0) := (others => '0');


    signal wst_push   : bit                      := '0';
    signal wst_pop    : bit                      := '0';
    signal wst_din    : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t0     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t1     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t2     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t3     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t4     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_t5     : bit_vector(7 downto 0)   := (others => '0');
    signal wst_swp2   : bit                      := '0';
    signal wst_rot2   : bit                      := '0';
    signal wsp_out    : bit_vector(7 downto 0)   := (others => '0');

    signal rst_push   : bit                      := '0';
    signal rst_pop    : bit                      := '0';
    signal rst_din    : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t0     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t1     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t2     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t3     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t4     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_t5     : bit_vector(7 downto 0)   := (others => '0');
    signal rst_swp2   : bit                      := '0';
    signal rst_rot2   : bit                      := '0';
    signal rsp_out    : bit_vector(7 downto 0)   := (others => '0');

    signal src_t0     : bit_vector(7 downto 0)   := (others => '0');
    signal src_t1     : bit_vector(7 downto 0)   := (others => '0');
    signal src_t2     : bit_vector(7 downto 0)   := (others => '0');
    signal src_t3     : bit_vector(7 downto 0)   := (others => '0');
    signal src_t4     : bit_vector(7 downto 0)   := (others => '0');
    signal src_t5     : bit_vector(7 downto 0)   := (others => '0');
    signal src_push   : bit                      := '0';
    signal src_pop    : bit                      := '0';
    signal src_din    : bit_vector(7 downto 0)   := (others => '0');
    signal dst_push   : bit                      := '0';
    signal dst_din    : bit_vector(7 downto 0)   := (others => '0');

    signal dbus_in    : bit_vector(7 downto 0)   := (others => '0');
    signal dbus_out   : bit_vector(23 downto 0)  := (others => '0');
    signal rflg_out   : bit_vector(7 downto 0)   := (others => '0');

    signal tmp0_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp0_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp0_flg   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp1_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp1_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp1_flg   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp2_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp2_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp2_flg   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp3_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp3_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp3_flg   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp4_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp4_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp4_flg   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp5_in    : bit_vector(7 downto 0)   := (others => '0');
    signal tmp5_out   : bit_vector(7 downto 0)   := (others => '0');
    signal tmp5_flg   : bit_vector(7 downto 0)   := (others => '0');

    signal pc_in      : bit_vector(15 downto 0)  := x"0100";  -- reset vector
    signal pc_out     : bit_vector(15 downto 0)  := (others => '0');
    signal pc_stat    : bit_vector(7 downto 0)   := (others => '0');
    signal ir_in      : bit_vector(7 downto 0)   := (others => '0');
    signal ir_out     : bit_vector(7 downto 0)   := (others => '0');
    signal ir_stat    : bit_vector(7 downto 0)   := (others => '0');

    signal op_sel     : bit_vector(31 downto 0)  := (others => '0');
    signal mode_keep  : bit                     := '0';
    signal mode_ret   : bit                     := '0';
    signal mode_short : bit                     := '0';

    --- Instruction Signals
    signal brk_op        : bit := '0';

    signal lit_op        : bit := '0';
    signal lit_read1     : bit := '0';
    signal lit_read2     : bit := '0';
    signal lit_read3     : bit := '0';
    signal lit_push1     : bit := '0';
    signal lit_push2     : bit := '0';
    signal lit_push3     : bit := '0';

    signal pop_op        : bit := '0';
    signal pop_exec1     : bit := '0';
    signal pop_exec2     : bit := '0';

    signal inc_op        : bit := '0';
    signal inc_capture   : bit := '0';
    signal inc_pop1      : bit := '0';
    signal inc_pop2      : bit := '0';
    signal inc_push1     : bit := '0';
    signal inc_push2     : bit := '0';
    signal inc_push3     : bit := '0';
    signal inc_push4     : bit := '0';
    signal inc_push5     : bit := '0';
    signal inc_carry     : bit := '0';
    signal inc_chain     : bit_vector(8 downto 0) := (others => '0');
    signal inc_high      : bit_vector(7 downto 0) := (others => '0');

    signal nip_op        : bit := '0';
    signal nip_capture   : bit := '0';
    signal nip_pop1      : bit := '0';
    signal nip_pop2      : bit := '0';
    signal nip_pop3      : bit := '0';
    signal nip_pop4      : bit := '0';
    signal nip_push1     : bit := '0';
    signal nip_push2     : bit := '0';
    signal nip_push3     : bit := '0';
    signal nip_push4     : bit := '0';
    signal nip_push5     : bit := '0';
    signal nip_push6     : bit := '0';

    signal swp_op        : bit := '0';
    signal swp_capture   : bit := '0';
    signal swp_pop1      : bit := '0';
    signal swp_pop2      : bit := '0';
    signal swp_push1     : bit := '0';
    signal swp_push2     : bit := '0';

    signal swp2_op       : bit := '0';
    signal swp2_capture  : bit := '0';
    signal swp2_direct   : bit := '0';
    signal swp2_push1    : bit := '0';

    signal swp2_push2    : bit := '0';
    signal swp2_push3    : bit := '0';
    signal swp2_push4    : bit := '0';

    signal rot_op        : bit := '0';
    signal rot_capture   : bit := '0';
    signal rot_pop1      : bit := '0';
    signal rot_pop2      : bit := '0';
    signal rot_pop3      : bit := '0';
    signal rot_push1     : bit := '0';
    signal rot_push2     : bit := '0';
    signal rot_push3     : bit := '0';

    signal rot2_op       : bit := '0';
    signal rot2_capture  : bit := '0';
    signal rot2_direct   : bit := '0';
    signal rot2_push1    : bit := '0';
    signal rot2_push2    : bit := '0';
    signal rot2_push3    : bit := '0';
    signal rot2_push4    : bit := '0';
    signal rot2_push5    : bit := '0';
    signal rot2_push6    : bit := '0';

    signal dup_op        : bit := '0';
    signal dup_capture   : bit := '0';
    signal dup_push1     : bit := '0';
    signal dup_push2     : bit := '0';
    signal dup_push3     : bit := '0';
    signal dup_push4     : bit := '0';
    signal dup_push5     : bit := '0';
    signal dup_push6     : bit := '0';

    signal ovr_op        : bit := '0';
    signal ovr_capture   : bit := '0';
    signal ovr_push1     : bit := '0';
    signal ovr_push2     : bit := '0';
    signal ovr_push3     : bit := '0';
    signal ovr_push4     : bit := '0';
    signal ovr_push5     : bit := '0';
    signal ovr_push6     : bit := '0';
    signal ovr_push7     : bit := '0';
    signal ovr_push8     : bit := '0';
    signal ovr_push9     : bit := '0';

    signal sth_op        : bit := '0';
    signal sth_capture   : bit := '0';
    signal sth_pop1      : bit := '0';
    signal sth_pop2      : bit := '0';
    signal sth_push1     : bit := '0';

    signal sth_push2     : bit := '0';
    signal sth_push3     : bit := '0';

    signal ari_op        : bit := '0';
    signal ari_capture   : bit := '0';
    signal ari_pop1      : bit := '0';
    signal ari_pop2      : bit := '0';
    signal ari_pop3      : bit := '0';
    signal ari_pop4      : bit := '0';
    signal ari_push1     : bit := '0';
    signal ari_push2     : bit := '0';
    signal cmp_op        : bit := '0';

    signal jmp_op        : bit := '0';
    signal jmp_read      : bit := '0';
    signal jmp_set       : bit := '0';
    signal jmp_pop1      : bit := '0';
    signal jmp_pop2      : bit := '0';

    signal jcn_op        : bit := '0';
    signal jcn_capture   : bit := '0';
    signal jcn_pop1      : bit := '0';
    signal jcn_pop2      : bit := '0';
    signal jcn_pop3      : bit := '0';
    signal jcn_condition : bit := '0';
    signal jcn_set       : bit := '0';

    signal jsr_op        : bit := '0';
    signal jsr_capture   : bit := '0';
    signal jsr_pop1      : bit := '0';
    signal jsr_pop2      : bit := '0';
    signal jsr_return_capture : bit := '0';
    signal jsr_push1     : bit := '0';
    signal jsr_push2     : bit := '0';
    signal jsr_set       : bit := '0';

    signal jci_op        : bit := '0';
    signal jmi_op        : bit := '0';
    signal jsi_op        : bit := '0';
    signal imm_read1     : bit := '0';
    signal imm_read2     : bit := '0';
    signal jci_capture   : bit := '0';
    signal jci_pop       : bit := '0';
    signal jci_condition : bit := '0';
    signal jci_set       : bit := '0';
    signal jmi_set       : bit := '0';
    signal jsi_return_capture : bit := '0';
    signal jsi_push1     : bit := '0';
    signal jsi_push2     : bit := '0';
    signal jsi_set       : bit := '0';

    signal ldz_op        : bit := '0';
    signal stz_op        : bit := '0';
    signal ldr_op        : bit := '0';
    signal str_op        : bit := '0';
    signal lda_op        : bit := '0';
    signal sta_op        : bit := '0';
    signal mem_load_op   : bit := '0';
    signal mem_store_op  : bit := '0';
    signal mem_capture   : bit := '0';
    signal mem_read1     : bit := '0';
    signal mem_read2     : bit := '0';
    signal mem_write1    : bit := '0';
    signal mem_write2    : bit := '0';
    signal mem_read      : bit := '0';
    signal mem_write     : bit := '0';
    signal mem_pop1      : bit := '0';
    signal mem_pop2      : bit := '0';
    signal mem_pop3      : bit := '0';
    signal mem_pop4      : bit := '0';
    signal mem_load_push1 : bit := '0';
    signal mem_load_push2 : bit := '0';
    signal mem_zero_page : bit := '0';
    signal mem_addr_base : bit_vector(15 downto 0) := (others => '0');
    signal mem_addr_next : bit_vector(15 downto 0) := (others => '0');
    signal mem_addr      : bit_vector(15 downto 0) := (others => '0');
    signal mem_write_data : bit_vector(7 downto 0) := (others => '0');

    signal addr_calc     : bit := '0';
    signal addr_offset   : bit_vector(15 downto 0) := (others => '0');
    signal pc_fetch      : bit := '0';
    signal pc_internal_read : bit := '0';
    signal pc_load       : bit := '0';
    signal pc_relative_load : bit := '0';
    signal pc_absolute_load : bit := '0';

    signal cycle         : bit_vector(7 downto 0) := (others => '0');
    signal rst_en        : bit := '0';
    signal pc_read       : bit := '0';
    signal pc_inc        : bit := '0';
begin
    ---
    --- Component Connections
    ---
    work_str : stack    port map ( CLK  => CLK,
                                   RST  => RST,
                                   PUSH => wst_push,
                                   POP  => wst_pop,
                                   SWP2 => wst_swp2,
                                   ROT2 => wst_rot2,
                                   DIN  => wst_din,
                                   T0   => wst_t0,
                                   T1   => wst_t1,
                                   T2   => wst_t2,
                                   T3   => wst_t3,
                                   T4   => wst_t4,
                                   T5   => wst_t5,
                                   SP   => wsp_out );

    ret_st   : stack    port map ( CLK  => CLK,
                                   RST  => RST,
                                   PUSH => rst_push,
                                   POP  => rst_pop,
                                   SWP2 => rst_swp2,
                                   ROT2 => rst_rot2,
                                   DIN  => rst_din,
                                   T0   => rst_t0,
                                   T1   => rst_t1,
                                   T2   => rst_t2,
                                   T3   => rst_t3,
                                   T4   => rst_t4,
                                   T5   => rst_t5,
                                   SP   => rsp_out );

    pcr      : gpr_ext  port map ( PL => pc_in,
                                   CLK => CLK,
                                   FLG => pc_stat,
                                   DAT => pc_out );

    irr      : gpr      port map ( PL => ir_in,
                                   CLK => CLK,
                                   FLG => ir_stat,
                                   DAT => ir_out );


    tmp0_reg : gpr      port map ( PL => tmp0_in,
                                   CLK => CLK,
                                   FLG => tmp0_flg,
                                   DAT => tmp0_out );


    tmp1_reg : gpr      port map ( PL => tmp1_in,
                                   CLK => CLK,
                                   FLG => tmp1_flg,
                                   DAT => tmp1_out );

    tmp2_reg : gpr      port map ( PL => tmp2_in,
                                   CLK => CLK,
                                   FLG => tmp2_flg,
                                   DAT => tmp2_out );

    tmp3_reg : gpr      port map ( PL => tmp3_in,
                                   CLK => CLK,
                                   FLG => tmp3_flg,
                                   DAT => tmp3_out );

    tmp4_reg : gpr      port map ( PL => tmp4_in,
                                   CLK => CLK,
                                   FLG => tmp4_flg,
                                   DAT => tmp4_out );

    tmp5_reg : gpr      port map ( PL => tmp5_in,
                                   CLK => CLK,
                                   FLG => tmp5_flg,
                                   DAT => tmp5_out );

    cycle_ctr : counter port map ( RST => rst_en,
                                   CLK => CLK,
                                   CTR => cycle );

    op_dec   : demux5x32 port map ( DAT   => ir_out(4 downto 0),
                                    DEMUX => op_sel );

    aluphy   : alu      port map ( A    => alu_a,
                                   B    => alu_b,
                                   OP   => alu_op,
                                   SFLG => alu_sflg,
                                   RES  => alu_res );

    aluphy_ext : alu_ext port map ( A    => alu_ext_a,
                                    B    => alu_ext_b,
                                    OP   => alu_op,
                                    MODF => alu_modf,
                                    SFLG => alu_ext_sflg,
                                    RES  => alu_ext_res );

    ---
    --- Instruction Decoding
    ---
    mode_keep   <= ir_out(7);
    mode_ret    <= ir_out(6);
    mode_short  <= ir_out(5);

    brk_op      <= op_sel(0) and not mode_keep and not mode_ret and not mode_short and cycle(1) and not RST;

    lit_op      <= op_sel(0)  and mode_keep  and not RST;
    lit_read1   <= lit_op and not mode_short and cycle(2);
    lit_read2   <= lit_op and     mode_short and cycle(2);
    lit_read3   <= lit_op and     mode_short and cycle(3);
    lit_push1   <= lit_op and not mode_short and cycle(3);
    lit_push2   <= lit_op and     mode_short and cycle(3);
    lit_push3   <= lit_op and     mode_short and cycle(4);

    inc_op      <= op_sel(1) and not RST;
    inc_capture <= inc_op and cycle(1);
    inc_pop1    <= inc_op and not mode_keep and cycle(1);
    inc_pop2    <= inc_op and mode_short and not mode_keep and cycle(2);
    inc_push1   <= inc_op and not mode_short and cycle(2);
    inc_push2   <= inc_op and mode_short and not mode_keep and cycle(3);
    inc_push3   <= inc_op and mode_short and not mode_keep and cycle(4);
    inc_push4   <= inc_op and mode_short and mode_keep and cycle(2);
    inc_push5   <= inc_op and mode_short and mode_keep and cycle(3);

    pop_op      <= op_sel(2) and not RST;
    pop_exec1   <= pop_op and not mode_keep and cycle(1);
    pop_exec2   <= pop_op and mode_short and not mode_keep and cycle(2);

    nip_op      <= op_sel(3) and not RST;
    nip_capture <= nip_op and cycle(1);
    nip_pop1    <= nip_op and not mode_keep and cycle(1);
    nip_pop2    <= nip_op and not mode_keep and cycle(2);
    nip_pop3    <= nip_op and mode_short and not mode_keep and cycle(3);
    nip_pop4    <= nip_op and mode_short and not mode_keep and cycle(4);
    nip_push1   <= nip_op and not mode_short and not mode_keep and cycle(3);
    nip_push2   <= nip_op and not mode_short and mode_keep and cycle(2);
    nip_push3   <= nip_op and mode_short and not mode_keep and cycle(5);
    nip_push4   <= nip_op and mode_short and not mode_keep and cycle(6);
    nip_push5   <= nip_op and mode_short and mode_keep and cycle(2);
    nip_push6   <= nip_op and mode_short and mode_keep and cycle(3);

    swp_op      <= op_sel(4) and not mode_short and not RST;
    swp_capture <= swp_op and cycle(1);
    swp_pop1    <= swp_op and not mode_keep and cycle(1);
    swp_pop2    <= swp_op and not mode_keep and cycle(2);
    swp_push1   <= swp_op and ((not mode_keep and cycle(3)) or (mode_keep and cycle(2)));
    swp_push2   <= swp_op and ((not mode_keep and cycle(4)) or (mode_keep and cycle(3)));

    swp2_op      <= op_sel(4) and mode_short and not RST;
    swp2_capture <= swp2_op and mode_keep and cycle(1);
    swp2_direct  <= swp2_op and not mode_keep and cycle(1);
    swp2_push1   <= swp2_op and mode_keep and cycle(2);
    swp2_push2   <= swp2_op and mode_keep and cycle(3);
    swp2_push3   <= swp2_op and mode_keep and cycle(4);
    swp2_push4   <= swp2_op and mode_keep and cycle(5);

    rot_op      <= op_sel(5) and not mode_short and not RST;
    rot_capture <= rot_op and cycle(1);
    rot_pop1    <= rot_op and not mode_keep and cycle(1);
    rot_pop2    <= rot_op and not mode_keep and cycle(2);
    rot_pop3    <= rot_op and not mode_keep and cycle(3);
    rot_push1   <= rot_op and ((not mode_keep and cycle(4)) or (mode_keep and cycle(2)));
    rot_push2   <= rot_op and ((not mode_keep and cycle(5)) or (mode_keep and cycle(3)));
    rot_push3   <= rot_op and ((not mode_keep and cycle(6)) or (mode_keep and cycle(4)));

    rot2_op      <= op_sel(5) and mode_short and not RST;
    rot2_capture <= rot2_op and mode_keep and cycle(1);
    rot2_direct  <= rot2_op and not mode_keep and cycle(1);
    rot2_push1   <= rot2_op and mode_keep and cycle(2);
    rot2_push2   <= rot2_op and mode_keep and cycle(3);
    rot2_push3   <= rot2_op and mode_keep and cycle(4);
    rot2_push4   <= rot2_op and mode_keep and cycle(5);
    rot2_push5   <= rot2_op and mode_keep and cycle(6);
    rot2_push6   <= rot2_op and mode_keep and cycle(7);

    dup_op      <= op_sel(6) and not RST;
    dup_capture <= dup_op and mode_short and cycle(1);
    dup_push1   <= dup_op and not mode_short and cycle(1);
    dup_push2   <= dup_op and not mode_short and mode_keep and cycle(2);
    dup_push3   <= dup_op and mode_short and cycle(2);
    dup_push4   <= dup_op and mode_short and cycle(3);

    dup_push5   <= dup_op and mode_short and mode_keep and cycle(4);
    dup_push6   <= dup_op and mode_short and mode_keep and cycle(5);

    ovr_op      <= op_sel(7) and not RST;
    ovr_capture <= ovr_op and cycle(1);
    ovr_push1   <= ovr_op and not mode_short and cycle(2);
    ovr_push2   <= ovr_op and not mode_short and mode_keep and cycle(3);
    ovr_push3   <= ovr_op and not mode_short and mode_keep and cycle(4);
    ovr_push4   <= ovr_op and mode_short and cycle(2);
    ovr_push5   <= ovr_op and mode_short and cycle(3);
    ovr_push6   <= ovr_op and mode_short and mode_keep and cycle(4);
    ovr_push7   <= ovr_op and mode_short and mode_keep and cycle(5);
    ovr_push8   <= ovr_op and mode_short and mode_keep and cycle(6);
    ovr_push9   <= ovr_op and mode_short and mode_keep and cycle(7);

    sth_op      <= op_sel(15) and not RST;
    sth_capture <= sth_op and cycle(1);
    sth_pop1    <= sth_op and not mode_keep and cycle(1);

    sth_pop2    <= sth_op and mode_short and not mode_keep and cycle(2);
    sth_push1   <= sth_op and not mode_short and cycle(2);
    sth_push2   <= sth_op and mode_short and ((not mode_keep and cycle(3)) or (mode_keep and cycle(2)));
    sth_push3   <= sth_op and mode_short and ((not mode_keep and cycle(4)) or (mode_keep and cycle(3)));

    ari_op      <= (   op_sel(8)  or op_sel(9)  or op_sel(10) or op_sel(11)
                    or op_sel(24) or op_sel(25) or op_sel(26) or op_sel(27)
                    or op_sel(28) or op_sel(29) or op_sel(30) or op_sel(31))
                    and not RST;

    -- EQU/NEQ/GTH/LTH always push one byte, even in short mode
    cmp_op      <= op_sel(8) or op_sel(9) or op_sel(10) or op_sel(11);
    ari_capture <= ari_op and cycle(1);
    ari_pop1    <= ari_op and not mode_keep and cycle(1);
    ari_pop2    <= ari_op and not mode_keep and cycle(2);
    ari_pop3    <= ari_op and mode_short and not mode_keep and cycle(3);
    ari_pop4    <= ari_op and mode_short and not mode_keep and not op_sel(31) and cycle(4);
    ari_push1   <= (ari_op and not mode_short and not mode_keep and cycle(3))
                or (ari_op and not mode_short and mode_keep and cycle(2))
                or (ari_op and mode_short and mode_keep and cycle(2))
                or (ari_op and mode_short and not mode_keep and op_sel(31) and cycle(4))
                or (ari_op and mode_short and not mode_keep and not op_sel(31) and cycle(5));

    ari_push2   <= ((ari_op and mode_short and mode_keep and cycle(3))
                or (ari_op and mode_short and not mode_keep and op_sel(31) and cycle(5))
                or (ari_op and mode_short and not mode_keep and not op_sel(31) and cycle(6)))
                and not cmp_op;


    jmp_op      <= op_sel(12) and not RST;
    jmp_read    <= jmp_op and cycle(1);
    jmp_set     <= jmp_op and cycle(2);
    jmp_pop1    <= jmp_op and not mode_keep and cycle(1);
    jmp_pop2    <= jmp_op and mode_short and not mode_keep and cycle(2);

    jcn_op      <= op_sel(13) and not RST;
    jcn_capture <= jcn_op and cycle(1);
    jcn_pop1    <= jcn_op and not mode_keep and cycle(1);
    jcn_pop2    <= jcn_op and not mode_keep and cycle(2);
    jcn_pop3    <= jcn_op and mode_short and not mode_keep and cycle(3);
    jcn_condition <= (not mode_short and
                      (tmp1_out(7) or tmp1_out(6) or tmp1_out(5) or tmp1_out(4) or
                       tmp1_out(3) or tmp1_out(2) or tmp1_out(1) or tmp1_out(0)))
                  or (mode_short and
                      (tmp2_out(7) or tmp2_out(6) or tmp2_out(5) or tmp2_out(4) or
                       tmp2_out(3) or tmp2_out(2) or tmp2_out(1) or tmp2_out(0)));
    jcn_set     <= jcn_op and jcn_condition and cycle(2);

    jsr_op      <= op_sel(14) and not RST;
    jsr_capture <= jsr_op and cycle(1);
    jsr_pop1    <= jsr_op and not mode_keep and cycle(1);
    jsr_pop2    <= jsr_op and mode_short and not mode_keep and cycle(2);
    jsr_return_capture <= jsr_op and cycle(2);
    jsr_push1   <= jsr_op and cycle(3);
    jsr_push2   <= jsr_op and cycle(4);
    jsr_set     <= jsr_op and cycle(2);

    jci_op      <= op_sel(0) and not mode_keep and not mode_ret and mode_short and not RST;
    jmi_op      <= op_sel(0) and not mode_keep and mode_ret and not mode_short and not RST;
    jsi_op      <= op_sel(0) and not mode_keep and mode_ret and mode_short and not RST;
    imm_read1   <= (jci_op or jmi_op or jsi_op) and cycle(2);
    imm_read2   <= (jci_op or jmi_op or jsi_op) and cycle(3);
    jci_capture <= jci_op and cycle(1);
    jci_pop     <= jci_capture;
    jci_condition <= tmp2_out(7) or tmp2_out(6) or tmp2_out(5) or tmp2_out(4) or
                     tmp2_out(3) or tmp2_out(2) or tmp2_out(1) or tmp2_out(0);
    jci_set     <= jci_op and jci_condition and cycle(4);
    jmi_set     <= jmi_op and cycle(4);
    jsi_return_capture <= jsi_op and cycle(4);
    jsi_push1   <= jsi_op and cycle(5);
    jsi_push2   <= jsi_op and cycle(6);
    jsi_set     <= jsi_op and cycle(6);

    ldz_op      <= op_sel(16) and not RST;
    stz_op      <= op_sel(17) and not RST;
    ldr_op      <= op_sel(18) and not RST;
    str_op      <= op_sel(19) and not RST;
    lda_op      <= op_sel(20) and not RST;
    sta_op      <= op_sel(21) and not RST;

    mem_load_op  <= ldz_op or ldr_op or lda_op;
    mem_store_op <= stz_op or str_op or sta_op;
    mem_capture  <= (mem_load_op or mem_store_op) and cycle(1);
    mem_read1    <= mem_load_op and cycle(2);
    mem_read2    <= mem_load_op and mode_short and cycle(3);
    mem_write1   <= mem_store_op and cycle(2);
    mem_write2   <= mem_store_op and mode_short and cycle(3);
    mem_read     <= mem_read1 or mem_read2;
    mem_write    <= mem_write1 or mem_write2;

    mem_pop1 <= (mem_load_op or mem_store_op) and not mode_keep and cycle(1);
    mem_pop2 <= (lda_op or mem_store_op) and not mode_keep and cycle(2);
    mem_pop3 <= (((stz_op or str_op) and mode_short) or sta_op) and not mode_keep and cycle(3);
    mem_pop4 <= sta_op and mode_short and not mode_keep and cycle(4);

    mem_load_push1 <= (mem_load_op and not mode_short and cycle(3))
                   or (mem_load_op and mode_short and cycle(4));
    mem_load_push2 <= mem_load_op and mode_short and cycle(5);
    mem_zero_page  <= ldz_op or stz_op;

    ---
    --- ALU Connections
    ---
    alu_a_gen : for i in 0 to 7 generate
        alu_a(i) <= (inc_op and alu_one(i)) or (not inc_op and src_t1(i));
        alu_b(i) <= src_t0(i);
    end generate alu_a_gen;

    alu_modf <= "001" when addr_calc = '1' else ir_out(7 downto 5);

    addr_calc <= ((jmp_op or jcn_op or jsr_op) and not mode_short and cycle(2))
              or ((ldr_op or str_op) and (cycle(2) or cycle(3)))
              or ((jci_op or jmi_op) and cycle(4))
              or (jsi_op and cycle(6));

    addr_offset <= tmp0_out & tmp1_out
                when (jci_op = '1' or jmi_op = '1' or jsi_op = '1')
                else sign_extend8(tmp0_out);

    alu_ext_a_gen : for i in 0 to 7 generate
        alu_ext_a(i) <= (not addr_calc and
                         ((src_t1(i) and op_sel(31)) or (src_t2(i) and not op_sel(31))))
                      or (addr_calc and pc_out(i));
        alu_ext_a(i + 8) <= (not addr_calc and
                             ((src_t2(i) and op_sel(31)) or (src_t3(i) and not op_sel(31))))
                          or (addr_calc and pc_out(i + 8));

        alu_ext_b(i) <= (not addr_calc and src_t0(i)) or (addr_calc and addr_offset(i));
        alu_ext_b(i + 8) <= (not addr_calc and src_t1(i) and not op_sel(31))
                          or (addr_calc and addr_offset(i + 8));
    end generate alu_ext_a_gen;

    alu_op(11) <= op_sel(31);
    alu_op(10) <= op_sel(30);
    alu_op(9)  <= op_sel(29);
    alu_op(8)  <= op_sel(28);
    alu_op(7)  <= op_sel(8);
    alu_op(6)  <= op_sel(9);
    alu_op(5)  <= op_sel(10);
    alu_op(4)  <= op_sel(11);
    alu_op(3)  <= op_sel(24) or inc_op or addr_calc;
    alu_op(2)  <= op_sel(25);
    alu_op(1)  <= op_sel(26);
    alu_op(0)  <= op_sel(27);

    inc_carry <= src_t0(7) and src_t0(6) and src_t0(5) and src_t0(4)

               and src_t0(3) and src_t0(2) and src_t0(1) and src_t0(0);
    inc_chain(0) <= inc_carry;

    inc2_gen : for i in 0 to 7 generate
        inc_high(i) <= src_t1(i) xor inc_chain(i);
        inc_chain(i + 1) <= src_t1(i) and inc_chain(i);
    end generate inc2_gen;

    ---
    --- Temporary Registers
    ---

    tmp_in_gen : for i in 0 to 7 generate
        tmp0_in(i) <= (inc_capture and alu_res(i))
                    or ((ari_capture and not mode_short) and alu_res(i))
                    or ((ari_capture and mode_short) and alu_ext_res(i))
                    or ((   nip_capture or swp_capture
                         or rot_capture or sth_capture
                         or ovr_capture or dup_capture
                         or swp2_capture or rot2_capture
                         or jmp_read or jcn_capture or jsr_capture or mem_capture) and src_t0(i))
                    or (imm_read1 and DIN(i));

        tmp1_in(i) <= (inc_capture and mode_short and inc_high(i))
                    or (ari_capture and mode_short and alu_ext_res(i + 8))
                    or ((nip_capture or swp_capture or rot_capture or sth_capture
                         or ovr_capture or dup_capture or swp2_capture or rot2_capture
                         or (jmp_read and mode_short) or jcn_capture or (jsr_capture and mode_short)
                         or mem_capture) and src_t1(i))
                    or (imm_read2 and DIN(i));

        tmp2_in(i) <= ((rot_capture or ovr_capture or swp2_capture or rot2_capture) and src_t2(i))
                    or ((jcn_capture and mode_short) and src_t2(i))
                    or (jci_capture and src_t0(i))
                    or ((mem_capture and ((sta_op) or ((stz_op or str_op) and mode_short))) and src_t2(i))
                    or (jsr_return_capture and pc_out(i + 8))
                    or (jsi_return_capture and pc_out(i + 8))
                    or (mem_read1 and DIN(i))
                    or (lit_read3 and DIN(i));
        tmp3_in(i) <= ((ovr_capture or swp2_capture or rot2_capture) and src_t3(i))
                    or (mem_capture and sta_op and mode_short and src_t3(i))
                    or (jsr_return_capture and pc_out(i))
                    or (jsi_return_capture and pc_out(i))
                    or (mem_read2 and DIN(i))
                    or ((lit_read1 or lit_read2) and DIN(i));
        tmp4_in(i) <= rot2_capture and src_t4(i);
        tmp5_in(i) <= rot2_capture and src_t5(i);
    end generate tmp_in_gen;

    tmp0_flg(0) <= RST;
    tmp0_flg(1) <= '0';
    tmp0_flg(2) <= '0';
    tmp0_flg(3) <= '0';
    tmp0_flg(4) <= '0';
    tmp0_flg(5) <= '0';
    tmp0_flg(6) <= inc_capture or ari_capture or nip_capture or swp_capture or rot_capture or sth_capture or ovr_capture or dup_capture
                 or swp2_capture or rot2_capture or jmp_read or jcn_capture or jsr_capture or mem_capture or imm_read1;
    tmp0_flg(7) <= '1';

    tmp1_flg(0) <= RST;
    tmp1_flg(1) <= '0';
    tmp1_flg(2) <= '0';
    tmp1_flg(3) <= '0';
    tmp1_flg(4) <= '0';
    tmp1_flg(5) <= '0';
    tmp1_flg(6) <= inc_capture or (ari_capture and mode_short)
                 or nip_capture or swp_capture or rot_capture or sth_capture or ovr_capture or dup_capture
                 or swp2_capture or rot2_capture or (jmp_read and mode_short) or jcn_capture
                 or (jsr_capture and mode_short) or mem_capture or imm_read2;
    tmp1_flg(7) <= '1';

    tmp2_flg(0) <= RST;
    tmp2_flg(1) <= '0';
    tmp2_flg(2) <= '0';
    tmp2_flg(3) <= '0';
    tmp2_flg(4) <= '0';
    tmp2_flg(5) <= '0';
    tmp2_flg(6) <= rot_capture or ovr_capture or swp2_capture or rot2_capture or lit_read3
                 or (jcn_capture and mode_short) or jci_capture
                 or (mem_capture and (sta_op or ((stz_op or str_op) and mode_short)))
                 or jsr_return_capture or jsi_return_capture or mem_read1;
    tmp2_flg(7) <= '1';

    tmp3_flg(0) <= RST;
    tmp3_flg(1) <= '0';
    tmp3_flg(2) <= '0';
    tmp3_flg(3) <= '0';
    tmp3_flg(4) <= '0';
    tmp3_flg(5) <= '0';
    tmp3_flg(6) <= ovr_capture or swp2_capture or rot2_capture or lit_read1 or lit_read2
                 or (mem_capture and sta_op and mode_short)
                 or jsr_return_capture or jsi_return_capture or mem_read2;
    tmp3_flg(7) <= '1';


    tmp4_flg(0) <= RST;
    tmp4_flg(1) <= '0';
    tmp4_flg(2) <= '0';
    tmp4_flg(3) <= '0';
    tmp4_flg(4) <= '0';
    tmp4_flg(5) <= '0';
    tmp4_flg(6) <= rot2_capture;
    tmp4_flg(7) <= '1';

    tmp5_flg(0) <= RST;
    tmp5_flg(1) <= '0';
    tmp5_flg(2) <= '0';
    tmp5_flg(3) <= '0';
    tmp5_flg(4) <= '0';
    tmp5_flg(5) <= '0';
    tmp5_flg(6) <= rot2_capture;
    tmp5_flg(7) <= '1';


    ---
    --- Stack Selection
    ---
    src_stack_gen : for i in 0 to 7 generate
        src_t0(i) <= (not mode_ret and wst_t0(i)) or (mode_ret and rst_t0(i));
        src_t1(i) <= (not mode_ret and wst_t1(i)) or (mode_ret and rst_t1(i));
        src_t2(i) <= (not mode_ret and wst_t2(i)) or (mode_ret and rst_t2(i));
        src_t3(i) <= (not mode_ret and wst_t3(i)) or (mode_ret and rst_t3(i));
        src_t4(i) <= (not mode_ret and wst_t4(i)) or (mode_ret and rst_t4(i));
        src_t5(i) <= (not mode_ret and wst_t5(i)) or (mode_ret and rst_t5(i));
    end generate src_stack_gen;

    wst_swp2 <= not mode_ret and swp2_direct;
    rst_swp2 <= mode_ret and swp2_direct;
    wst_rot2 <= not mode_ret and rot2_direct;
    rst_rot2 <= mode_ret and rot2_direct;

    src_pop <=    pop_exec1 or pop_exec2
               or inc_pop1 or inc_pop2

               or nip_pop1 or nip_pop2 or nip_pop3 or nip_pop4
               or swp_pop1 or swp_pop2
               or rot_pop1 or rot_pop2 or rot_pop3
               or sth_pop1 or sth_pop2
               or ari_pop1 or ari_pop2 or ari_pop3 or ari_pop4
               or jmp_pop1 or jmp_pop2
               or jcn_pop1 or jcn_pop2 or jcn_pop3
               or jsr_pop1 or jsr_pop2 or jci_pop
               or mem_pop1 or mem_pop2 or mem_pop3 or mem_pop4;

    src_push <=    lit_push1 or lit_push2 or lit_push3
                or inc_push1 or inc_push2 or inc_push3 or inc_push4 or inc_push5
                or nip_push1 or nip_push2 or nip_push3 or nip_push4 or nip_push5 or nip_push6
                or swp_push1 or swp_push2
                or rot_push1 or rot_push2 or rot_push3
                or dup_push1 or dup_push2 or dup_push3 or dup_push4 or dup_push5 or dup_push6
                or ovr_push1 or ovr_push2 or ovr_push3 or ovr_push4 or ovr_push5
                or ovr_push6 or ovr_push7 or ovr_push8 or ovr_push9
                or swp2_push1 or swp2_push2 or swp2_push3 or swp2_push4
                or rot2_push1 or rot2_push2 or rot2_push3 or rot2_push4 or rot2_push5 or rot2_push6
                or ari_push1 or ari_push2
                or mem_load_push1 or mem_load_push2 or jsi_push1 or jsi_push2;

    dst_push <= sth_push1 or sth_push2 or sth_push3 or jsr_push1 or jsr_push2;

    src_din_gen : for i in 0 to 7 generate
        src_din(i) <=    ((lit_push1 or lit_push2) and tmp3_out(i))
                      or (lit_push3 and tmp2_out(i))
                      or ((inc_push1 or nip_push1 or nip_push2) and tmp0_out(i))
                      or (ari_push1 and (not mode_short or cmp_op) and tmp0_out(i))
                      or (ari_push1 and mode_short and not cmp_op and tmp1_out(i))
                      or (ari_push2 and tmp0_out(i))
                      or ((inc_push2 or nip_push3 or nip_push5) and tmp1_out(i))
                      or ((inc_push3 or inc_push5 or nip_push4 or nip_push6) and tmp0_out(i))
                      or (inc_push4 and tmp1_out(i))
                      or (swp_push1 and tmp0_out(i))
                      or (swp_push2 and tmp1_out(i))
                      or (rot_push1 and tmp1_out(i))
                      or (rot_push2 and tmp0_out(i))
                      or (rot_push3 and tmp2_out(i))
                      or (dup_push1 and not mode_short and src_t0(i))
                      or (dup_push2 and not mode_short and src_t0(i))
                      or ((dup_push3 or dup_push5) and mode_short and tmp1_out(i))
                      or ((dup_push4 or dup_push6) and mode_short and tmp0_out(i))
                      or (ovr_push1 and not mode_short and tmp1_out(i))
                      or (ovr_push2 and not mode_short and tmp0_out(i))
                      or (ovr_push3 and not mode_short and tmp1_out(i))
                      or (ovr_push4 and mode_short and tmp3_out(i))
                      or (ovr_push5 and mode_short and tmp2_out(i))
                      or (ovr_push6 and mode_short and tmp1_out(i))
                      or (ovr_push7 and mode_short and tmp0_out(i))
                      or (ovr_push8 and mode_short and tmp3_out(i))
                      or (ovr_push9 and mode_short and tmp2_out(i))
                      or (swp2_push1 and tmp1_out(i))
                      or (swp2_push2 and tmp0_out(i))
                      or (swp2_push3 and tmp3_out(i))
                      or (swp2_push4 and tmp2_out(i))
                      or (rot2_push1 and tmp3_out(i))
                      or (rot2_push2 and tmp2_out(i))
                      or (rot2_push3 and tmp1_out(i))
                      or (rot2_push4 and tmp0_out(i))
                      or (rot2_push5 and tmp5_out(i))
                      or (rot2_push6 and tmp4_out(i))
                      or ((mem_load_push1 or jsi_push1) and tmp2_out(i))
                      or ((mem_load_push2 or jsi_push2) and tmp3_out(i));

        dst_din(i) <= (sth_push1 and not mode_short and tmp0_out(i))
                    or (sth_push2 and mode_short and tmp1_out(i))
                    or (sth_push3 and mode_short and tmp0_out(i))
                    or (jsr_push1 and tmp2_out(i))
                    or (jsr_push2 and tmp3_out(i));

        wst_din(i) <= (not mode_ret and src_din(i)) or (mode_ret and dst_din(i));
        rst_din(i) <= (mode_ret and src_din(i)) or (not mode_ret and dst_din(i));
    end generate src_din_gen;

    wst_push <= (not mode_ret and src_push) or (mode_ret and dst_push);
    rst_push <= (mode_ret and src_push) or (not mode_ret and dst_push);
    wst_pop  <= (not mode_ret and src_pop);
    rst_pop  <= (mode_ret and src_pop);

    ---
    --- Program Counter and Instruction Register
    ---
    pc_fetch <= cycle(0) or lit_read1 or lit_read2 or lit_read3 or imm_read1 or imm_read2;

    pc_internal_read <= ((jmp_op or jcn_op) and not mode_short and cycle(2))
                      or (jsr_op and cycle(2))
                      or ((ldr_op or str_op) and (cycle(2) or cycle(3)))
                      or ((jci_op or jmi_op or jsi_op) and cycle(4))
                      or (jsi_op and cycle(6));

    pc_read <= pc_fetch or pc_internal_read;
    pc_inc  <= cycle(1) or lit_read1 or lit_read2 or lit_read3 or imm_read1 or imm_read2;

    pc_relative_load <= (jmp_set and not mode_short)
                     or (jcn_set and not mode_short)
                     or (jsr_set and not mode_short)
                     or jci_set or jmi_set or jsi_set;
    pc_absolute_load <= (jmp_set and mode_short)
                     or (jcn_set and mode_short)
                     or (jsr_set and mode_short);
    pc_load <= pc_relative_load or pc_absolute_load;

    pc_in <= alu_ext_res when pc_relative_load = '1' else
             (tmp1_out & tmp0_out) when pc_absolute_load = '1' else
             pc_reset;

    -- Read (7), Write (6), Invert (5), ShiftR (4), ShiftL (3), Inc (2), Dcr (1), Reset (0)
    pc_stat(0) <= '0';
    pc_stat(1) <= '0';
    pc_stat(2) <= pc_inc and not RST;
    pc_stat(3) <= '0';
    pc_stat(4) <= '0';
    pc_stat(5) <= '0';
    pc_stat(6) <= RST or pc_load;
    pc_stat(7) <= pc_read and not RST;

    ir_in      <= dbus_in;
    ir_stat(0) <= RST;

    ir_stat(1) <= '0';
    ir_stat(2) <= '0';
    ir_stat(3) <= '0';
    ir_stat(4) <= '0';
    ir_stat(5) <= '0';
    ir_stat(6) <= cycle(0) and not RST;
    ir_stat(7) <= '1';

    dbus_in <= DIN;

    -- Address/data bus: instruction fetch uses PC; memory ops use mem_addr.
    dbus_out(23 downto 16) <= mem_write_data when mem_write = '1' else (others => '0');
    dbus_out(15 downto 0)  <= mem_addr when (mem_read or mem_write) = '1' else pc_out;
    DOUT <= dbus_out;

    --- Status Flag Setting
    --- Await (7)
    SFLG(7) <= brk_op;

    -- Memory address selection.
    mem_addr_gen : for i in 0 to 7 generate
        mem_addr_base(i) <= ((ldz_op or stz_op or lda_op or sta_op) and tmp0_out(i))
                          or ((ldr_op or str_op) and alu_ext_res(i));
        mem_addr_base(i + 8) <= ((lda_op or sta_op) and tmp1_out(i))
                              or ((ldr_op or str_op) and alu_ext_res(i + 8));
    end generate mem_addr_gen;

    mem_addr_next <= (x"00" & increment8(mem_addr_base(7 downto 0))) when mem_zero_page = '1'
                     else increment16(mem_addr_base);
    mem_addr <= mem_addr_next when (mem_read2 or mem_write2) = '1' else mem_addr_base;

    mem_write_gen : for i in 0 to 7 generate
        mem_write_data(i) <= ((stz_op or str_op) and not mode_short and mem_write1 and tmp1_out(i))
                           or ((stz_op or str_op) and mode_short and mem_write1 and tmp2_out(i))
                           or (sta_op and not mode_short and mem_write1 and tmp2_out(i))
                           or (sta_op and mode_short and mem_write1 and tmp3_out(i))
                           or ((stz_op or str_op) and mode_short and mem_write2 and tmp1_out(i))
                           or (sta_op and mode_short and mem_write2 and tmp2_out(i));
    end generate mem_write_gen;

    rflg_out(0) <= '0';
    rflg_out(1) <= '0';
    rflg_out(2) <= '0';
    rflg_out(3) <= '0';
    rflg_out(4) <= '0';
    rflg_out(5) <= '0';
    rflg_out(6) <= mem_write and not RST;
    rflg_out(7) <= (pc_fetch or mem_read) and not RST;
    RFLG <= rflg_out;

    rst_en <= RST;
end Wiring;
