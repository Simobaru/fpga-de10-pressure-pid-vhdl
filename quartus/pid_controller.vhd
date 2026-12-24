-- ============================================================================
--  BLOQUE 2: NUCLEO MATEMATICO DEL CONTROLADOR (ON-OFF / P / PI / PID / MANUAL)
--  Aritmetica discreta de 32 bits, anti-windup condicional y auto-repeticion
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pid_controller is
    port (
        clk        : in  std_logic;
        ctrl_tick  : in  std_logic;
        pv_counts  : in  std_logic_vector(11 downto 0);
        sw         : in  std_logic_vector(9 downto 0);
        key        : in  std_logic_vector(1 downto 0);
        u          : out std_logic_vector(9 downto 0);
        sp_psi     : out std_logic_vector(7 downto 0);
        pv_psi     : out std_logic_vector(7 downto 0);
        u_pct      : out std_logic_vector(6 downto 0);
        disp_aux   : out std_logic_vector(7 downto 0);
        ledr       : out std_logic_vector(9 downto 0)
    );
end entity;

architecture rtl of pid_controller is

    constant SP_PSI_INIT  : integer := 40;
    constant SP_PSI_MIN   : integer := 4;
    constant SP_PSI_MAX   : integer := 72;
    constant MAN_PCT_INIT : integer := 8;

    constant PV_FAULT_LOW : integer := 700;    -- < 0.85 V
    constant PV_LIM       : integer := 2500;   -- >= ~77 psi
    constant U_MAX        : integer := 1023;

    constant I_INIT : integer := 80 * 4096;
    constant I_LIM  : integer := U_MAX * 4096;

    constant KP_SOFT : integer := 8;
    constant KI_SOFT : integer := 8;
    constant KD_SOFT : integer := 6;

    constant KP_ORIG : integer := 24;
    constant KI_ORIG : integer := 20;
    constant KD_ORIG : integer := 15;

    function counts_to_psi(c : integer) return integer is
        variable x   : integer;
        variable res : integer;
    begin
        x := c - 819;
        if x <= 0 then
            return 0;
        end if;
        res := (x * 375 + 4096) / 8192;
        if res > 150 then
            res := 150;
        end if;
        return res;
    end function;

    function psi_to_counts(p : integer) return integer is
    begin
        return 819 + (p * 22364 + 512) / 1024;
    end function;

    signal key_s1, key_s2 : std_logic_vector(1 downto 0) := "11";
    signal sw_s1, sw_s2   : std_logic_vector(9 downto 0) := (others => '0');

    signal rep_cnt0 : natural range 0 to 63 := 0;
    signal rep_cnt1 : natural range 0 to 63 := 0;

    signal sp_psi_reg : integer range SP_PSI_MIN to SP_PSI_MAX := SP_PSI_INIT;
    signal sp_cnt     : integer range 819 to 2400 := 1693;
    signal man_pct    : integer range 0 to 100 := MAN_PCT_INIT;
    signal pv_prev    : integer range 0 to 4095 := 0;

    signal ctrl_s1 : std_logic := '0';
    signal pv_s1   : integer range 0 to 4095 := 0;
    signal e_s1    : integer range -4096 to 4096 := 0;
    signal dpv_s1  : integer range -4096 to 4096 := 0;

    signal on_state  : std_logic := '0';
    signal i_acc     : integer range -5000000 to 5000000 := I_INIT;
    signal u_reg     : unsigned(9 downto 0) := (others => '0');
    signal pv_i_reg  : integer range 0 to 4095 := 0;

begin

    u      <= std_logic_vector(u_reg);
    sp_psi <= std_logic_vector(to_unsigned(sp_psi_reg, 8));
    pv_psi <= std_logic_vector(to_unsigned(counts_to_psi(pv_i_reg), 8));
    u_pct  <= std_logic_vector(to_unsigned((to_integer(u_reg) * 801 + 4096) / 8192, 7));

    disp_aux <= std_logic_vector(to_unsigned(man_pct, 8)) when sw_s2(5) = '1' else
                std_logic_vector(to_unsigned((to_integer(u_reg) * 801 + 4096) / 8192, 8)) when sw_s2(8) = '1' else
                std_logic_vector(to_unsigned(sp_psi_reg, 8));

    -- Sincronizacion de entradas
    process(clk)
    begin
        if rising_edge(clk) then
            key_s1 <= key;
            key_s2 <= key_s1;
            sw_s1  <= sw;
            sw_s2  <= sw_s1;
        end if;
    end process;

    -- Ajuste de SP / Manual % con KEY0 (+) y KEY1 (-)
    process(clk)
        variable inc_req, dec_req : boolean;
        variable sp_next : integer range SP_PSI_MIN to SP_PSI_MAX;
    begin
        if rising_edge(clk) then
            if ctrl_tick = '1' then
                inc_req := false;
                dec_req := false;

                if key_s2(0) = '0' then
                    if rep_cnt0 = 0 then
                        inc_req := true;
                        rep_cnt0 <= 1;
                    elsif rep_cnt0 < 8 then
                        rep_cnt0 <= rep_cnt0 + 1;
                    else
                        if rep_cnt0 = 8 then
                            inc_req := true;
                            rep_cnt0 <= 9;
                        else
                            rep_cnt0 <= 8;
                        end if;
                    end if;
                else
                    rep_cnt0 <= 0;
                end if;

                if key_s2(1) = '0' then
                    if rep_cnt1 = 0 then
                        dec_req := true;
                        rep_cnt1 <= 1;
                    elsif rep_cnt1 < 8 then
                        rep_cnt1 <= rep_cnt1 + 1;
                    else
                        if rep_cnt1 = 8 then
                            dec_req := true;
                            rep_cnt1 <= 9;
                        else
                            rep_cnt1 <= 8;
                        end if;
                    end if;
                else
                    rep_cnt1 <= 0;
                end if;

                if sw_s2(5) = '1' then
                    if inc_req and man_pct < 100 then
                        man_pct <= man_pct + 1;
                    elsif dec_req and man_pct > 0 then
                        man_pct <= man_pct - 1;
                    end if;
                else
                    sp_next := sp_psi_reg;
                    if inc_req and sp_psi_reg < SP_PSI_MAX then
                        sp_next := sp_psi_reg + 1;
                    elsif dec_req and sp_psi_reg > SP_PSI_MIN then
                        sp_next := sp_psi_reg - 1;
                    end if;
                    sp_psi_reg <= sp_next;
                    sp_cnt     <= psi_to_counts(sp_next);
                end if;
            end if;
        end if;
    end process;

    -- Calculo matematico del controlador
    process(clk)
        variable pv_i, h_i        : integer;
        variable kp_v, ki_v, kd_v : integer;
        variable up, ui, ud, unsat: integer;
        variable u_new, i_new     : integer;
        variable on_v             : std_logic;
        variable sensor_fault     : boolean;
    begin
        if rising_edge(clk) then
            ctrl_s1 <= '0';

            if ctrl_tick = '1' then
                pv_i     := to_integer(unsigned(pv_counts));
                pv_i_reg <= pv_i;
                pv_s1    <= pv_i;
                e_s1     <= sp_cnt - pv_i;
                dpv_s1   <= pv_i - pv_prev;
                pv_prev  <= pv_i;
                ctrl_s1  <= '1';
            end if;

            if ctrl_s1 = '1' then
                sensor_fault := (pv_s1 < PV_FAULT_LOW);

                if sw_s2(0) = '0' or pv_s1 >= PV_LIM then
                    u_reg    <= (others => '0');
                    on_state <= '0';
                    i_acc    <= I_INIT;

                elsif sw_s2(5) = '1' then
                    u_new := (man_pct * 10476 + 512) / 1024;
                    if u_new > U_MAX then u_new := U_MAX; end if;
                    u_reg    <= to_unsigned(u_new, 10);
                    on_state <= '0';
                    i_acc    <= I_INIT;

                elsif sensor_fault and (sw_s2(7) = '0') then
                    u_reg    <= (others => '0');
                    on_state <= '0';
                    i_acc    <= I_INIT;

                else
                    if sw_s2(9) = '1' then
                        kp_v := KP_ORIG; ki_v := KI_ORIG; kd_v := KD_ORIG;
                    else
                        kp_v := KP_SOFT; ki_v := KI_SOFT; kd_v := KD_SOFT;
                    end if;

                    if sw_s2(4) = '1' then
                        on_state <= '0';
                        up := (kp_v * e_s1) / 16;
                        ui := i_acc / 4096;
                        ud := kd_v * dpv_s1;
                        unsat := up + ui - ud;

                        if unsat > U_MAX then u_new := U_MAX;
                        elsif unsat < 0 then u_new := 0;
                        else u_new := unsat; end if;
                        u_reg <= to_unsigned(u_new, 10);

                        if (unsat > U_MAX and e_s1 > 0) or (unsat < 0 and e_s1 < 0) then
                            null;
                        else
                            i_new := i_acc + ki_v * e_s1;
                            if i_new > I_LIM then i_new := I_LIM;
                            elsif i_new < -I_LIM then i_new := -I_LIM; end if;
                            i_acc <= i_new;
                        end if;

                    elsif sw_s2(3) = '1' then
                        on_state <= '0';
                        up := (kp_v * e_s1) / 16;
                        ui := i_acc / 4096;
                        unsat := up + ui;

                        if unsat > U_MAX then u_new := U_MAX;
                        elsif unsat < 0 then u_new := 0;
                        else u_new := unsat; end if;
                        u_reg <= to_unsigned(u_new, 10);

                        if (unsat > U_MAX and e_s1 > 0) or (unsat < 0 and e_s1 < 0) then
                            null;
                        else
                            i_new := i_acc + ki_v * e_s1;
                            if i_new > I_LIM then i_new := I_LIM;
                            elsif i_new < -I_LIM then i_new := -I_LIM; end if;
                            i_acc <= i_new;
                        end if;

                    elsif sw_s2(2) = '1' then
                        on_state <= '0';
                        up := (kp_v * e_s1) / 16;
                        unsat := up;

                        if unsat > U_MAX then u_new := U_MAX;
                        elsif unsat < 0 then u_new := 0;
                        else u_new := unsat; end if;
                        u_reg <= to_unsigned(u_new, 10);
                        i_acc <= I_INIT;

                    elsif sw_s2(1) = '1' then
                        if sw_s2(6) = '0' then h_i := 22;
                        else h_i := 44; end if;

                        on_v := on_state;
                        if e_s1 >= h_i then on_v := '1';
                        elsif e_s1 <= -h_i then on_v := '0'; end if;
                        on_state <= on_v;

                        if on_v = '1' then u_reg <= to_unsigned(U_MAX, 10);
                        else u_reg <= (others => '0'); end if;
                        i_acc <= I_INIT;

                    else
                        u_reg    <= (others => '0');
                        on_state <= '0';
                        i_acc    <= I_INIT;
                    end if;
                end if;
            end if;
        end if;
    end process;

    -- Asignacion de LEDs de estado
    ledr(0) <= '1' when u_reg /= 0 else '0';
    ledr(1) <= sw_s2(1) and (not sw_s2(5)) and (not sw_s2(4)) and (not sw_s2(3)) and (not sw_s2(2));
    ledr(2) <= sw_s2(2) and (not sw_s2(5)) and (not sw_s2(4)) and (not sw_s2(3));
    ledr(3) <= sw_s2(3) and (not sw_s2(5)) and (not sw_s2(4));
    ledr(4) <= sw_s2(4) and (not sw_s2(5));
    ledr(5) <= sw_s2(5);
    ledr(6) <= on_state;
    ledr(7) <= '1' when (sw_s2(5) = '1' or sw_s2(8) = '1') else '0';
    ledr(8) <= '1' when pv_i_reg < PV_FAULT_LOW else '0';
    ledr(9) <= '1' when pv_i_reg >= PV_LIM else '0';

end architecture;
