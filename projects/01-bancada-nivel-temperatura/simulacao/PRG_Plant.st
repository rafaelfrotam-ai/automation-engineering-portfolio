PROGRAM PRG_Plant
VAR CONSTANT
    H1_INIT : REAL := 100.0;  // Nível inicial T1 (%): toda a água começa no T1
    H2_INIT : REAL := 0.0;  // Nível inicial T2 (%) - H1_INIT + H2_INIT = 100 (volume total)
    VFD_T_ACEL : REAL := 5.0;  // Rampa de aceleração 0-100 % (s)
    VFD_T_DESACEL : REAL := 5.0;  // Rampa de desaceleração 100-0 % (s)
    VFD_F_MAX : REAL := 50.0;  // Frequência máxima (Hz)
    K_VALVE : REAL := 0.5657;  // Coeficiente da FV-102 (gravidade): equilíbrio em H1=(K_PUMP/K_VALVE)^2 = 50 % com bomba a 100 %
END_VAR
VAR
    SIM_SPEED : REAL := 1.0;  // Fator de aceleração da simulação
    CYCLE_S : REAL := 0.02;  // Ciclo da MainTask em s (conferir com a tarefa)
    RESET_SIM : BOOL;  // Pulso: volta ao estado inicial
    HV_101_ABERTURA : REAL := 100.0;  // Válvula manual HV-101 (0-100 %)
    K_PUMP : REAL := 4.0;  // Vazão da B001 a 100 % (%nível/s)
    HEAT_RATE : REAL := 0.5;  // Aquecimento da AE-001 (°C/s)
    LOSS : REAL := 0.01;  // Perda térmica para o ambiente (1/s)
    T_AMB : REAL := 25.0;  // Temperatura ambiente (°C)
    H_T1 : REAL := 100.0;  // Nível do tanque T1 (%)
    H_T2 : REAL := 0.0;  // Nível do tanque T2 (%)
    TEMP_T1 : REAL := 25.0;  // Temperatura da água do T1 (°C) - esquenta quando a bomba envia água quente do T2
    TEMP_T2 : REAL := 25.0;  // Temperatura da água em T2 (°C)
    Q_PUMP : REAL;  // Vazão T2->T1 (%/s)
    Q_VALVE : REAL;  // Vazão T1->T2 (%/s)
    sLSL101 : BOOL;  // chave de nível baixo do T1 (TRUE = água presente)
    sLSH101 : BOOL;  // chave de nível alto do T1 (TRUE = nível alto)
    sLSL102 : BOOL;  // chave de nível baixo do T2 (TRUE = água suficiente)
    dtS : REAL;  // tempo simulado deste ciclo (s) = ciclo x fator de aceleração
    rawSpan : REAL;  // amplitude da faixa bruta do transmissor (contagens)
    MODO_MANUAL : BOOL;  // TRUE: sensores definidos pelo operador
    MAN_LSL101 : BOOL := TRUE;  // LSL-101 (TRUE = água presente)
    MAN_LSH101 : BOOL;  // LSH-101 (TRUE = nível alto)
    MAN_LSL102 : BOOL := TRUE;  // LSL-102 (TRUE = água presente)
    TXT_SISTEMA : STRING(18);  // texto: sistema ligado/desligado
    TXT_MODO : STRING(30);  // texto: modo auto/manual
    TXT_FV : STRING(30);  // texto: estado da FV-102
    TXT_AE : STRING(30);  // texto: estado do aquecedor
    TXT_B : STRING(30);  // texto: estado da bomba
    TXT_SENS : STRING(30);  // texto: sensores em automático/manual
    SIS_DESL : BOOL;  // sistema desligado (destaque do botão DESLIGA)
    SIM_FALHA_LT : BOOL;  // TRUE: LT-101 entrega sinal fora da faixa
    SIM_FALHA_TT : BOOL;  // TRUE: TT-102 entrega sinal fora da faixa
    fbVFD : FB_Optidrive_Sim;  // --- Inversor simulado (Optidrive E3) que aciona a bomba B001 ---
    REF_VEL : REAL := 100.0;  // Referência de velocidade do inversor (%) - ajustável no visu
    SIM_FALHA_VFD : BOOL;  // TRUE: injeta falha do inversor
    VEL_MAX : BOOL;  // TRUE: velocidade em 100 % (destaque verde na tela)
    FREQ_MAX : BOOL;  // TRUE: frequência em 50 Hz (destaque verde na tela)
    COR_VEL : DWORD := 16#FFE1E1E1;  // cor de preenchimento de Vel (cinza; verde no máximo)
    COR_FREQ : DWORD := 16#FFE1E1E1;  // cor de preenchimento de Freq
    sInitSim : BOOL;  // TRUE depois da primeira varredura
    pSim : WORD;  // valor anterior de cmdSim
    codSim : INT;  // código do comando (cmdSim MOD 100)
    H1_ant : REAL;  // nível T1 antes do forçamento (%)
    H2_ant : REAL;  // nível T2 antes do forçamento (%)
END_VAR

REF_VEL := PRG_Sequenciador.VEL_REF;   // referência do inversor definida pelo sequenciador (por rodada)
dtS := CYCLE_S * SIM_SPEED;            // tempo simulado de cada ciclo (permite acelerar a simulação)

IF RESET_SIM THEN                      // pedido de reinício da simulação
    H_T1 := H1_INIT;                   // T1 volta cheio
    H_T2 := H2_INIT;                   // T2 volta vazio
    TEMP_T2 := T_AMB;                  // água do T2 na temperatura ambiente
    TEMP_T1 := T_AMB;                  // água do T1 na temperatura ambiente
    RESET_SIM := FALSE;                // consome o pulso
END_IF

// --- Inversor simulado: a saída B001 do CLP é o comando de marcha; a vazão segue a velocidade real ---
fbVFD(bRun := PLC_PRG.B001, bReset := PLC_PRG.B_ACK, bFalhaSim := SIM_FALHA_VFD,
      rRefPct := REF_VEL, rDt := dtS, rTAcel := VFD_T_ACEL, rTDesacel := VFD_T_DESACEL,
      rFreqMax := VFD_F_MAX);

// SENS MAN. só vale em MANUAL com o sistema ligado, igual aos comandos CMD_*; fora disso volta para SENS AUTO
IF PLC_PRG.AUTO OR NOT PLC_PRG.M_SISTEMA THEN MODO_MANUAL := FALSE; END_IF

IF NOT MODO_MANUAL THEN                // sensores no modo automático: a planta é calculada
// --- Vazões ---
Q_PUMP := 0.0;                         // sem vazão da bomba por padrão
IF (H_T2 > 0.0) AND (H_T1 < 100.0) THEN   // há água no T2 e espaço no T1
    // vazão proporcional à velocidade real do inversor e à abertura da HV-101
    Q_PUMP := K_PUMP * (fbVFD.rVelPct / 100.0) * LIMIT(0.0, HV_101_ABERTURA, 100.0) / 100.0;
END_IF

Q_VALVE := 0.0;                        // sem vazão da válvula por padrão
IF PLC_PRG.FV_102 AND (H_T1 > 0.0) AND (H_T2 < 100.0) THEN   // válvula aberta, água no T1 e espaço no T2
    Q_VALVE := K_VALVE * SQRT(H_T1);   // vazão por gravidade proporcional à raiz do nível do T1
END_IF

// --- Mistura de temperatura: a água que entra num tanque se mistura com a que já está nele ---
// FV (gravidade): água do T1 entra no T2; bomba: água do T2 entra no T1
TEMP_T2 := TEMP_T2 + Q_VALVE * dtS / MAX(H_T2 + Q_VALVE * dtS, 1.0) * (TEMP_T1 - TEMP_T2);   // T2 recebe água do T1
TEMP_T1 := TEMP_T1 + Q_PUMP * dtS / MAX(H_T1 + Q_PUMP * dtS, 1.0) * (TEMP_T2 - TEMP_T1);     // T1 recebe água do T2
TEMP_T1 := LIMIT(0.0, TEMP_T1 - LOSS * (TEMP_T1 - T_AMB) * dtS, 100.0);   // T1 perde calor para o ambiente

// --- Balanço de massa (tanques de mesma área) ---
H_T1 := LIMIT(0.0, H_T1 + (Q_PUMP - Q_VALVE) * dtS, 100.0);   // T1 ganha da bomba e perde pela válvula
H_T2 := LIMIT(0.0, H_T2 + (Q_VALVE - Q_PUMP) * dtS, 100.0);   // T2 ganha pela válvula e perde para a bomba

// --- Temperatura em T2 (aquecedor só aquece com água sobre a resistência) ---
IF PLC_PRG.AE_001 AND sLSL102 THEN     // aquecedor ligado e resistência coberta pela água
    TEMP_T2 := TEMP_T2 + HEAT_RATE * dtS;   // aquece o T2
END_IF
TEMP_T2 := LIMIT(0.0, TEMP_T2 - LOSS * (TEMP_T2 - T_AMB) * dtS, 100.0);   // T2 perde calor para o ambiente

// --- Chaves de nível com histerese ---
IF H_T1 > 10.0 THEN sLSL101 := TRUE; ELSIF H_T1 < 8.0 THEN sLSL101 := FALSE; END_IF     // LSL-101: liga >10 %, desliga <8 %
IF H_T1 >= 97.0 THEN sLSH101 := TRUE; ELSIF H_T1 < 95.0 THEN sLSH101 := FALSE; END_IF   // LSH-101: liga >=97 %, desliga <95 %
// LSL-102 fica acima da resistência: só indica água suficiente a partir de ~20 % do T2
IF H_T2 > 20.0 THEN sLSL102 := TRUE; ELSIF H_T2 < 18.0 THEN sLSL102 := FALSE; END_IF    // LSL-102: liga >20 %, desliga <18 %
// Os botões de sensores da tela (MAN_*) acompanham o estado real das chaves (leitura);
// ao passar para SENS MAN. eles partem do estado atual e podem ser alternados pelo operador
MAN_LSL101 := sLSL101;                 // espelha a chave LSL-101 na tela
MAN_LSH101 := sLSH101;                 // espelha a chave LSH-101 na tela
MAN_LSL102 := sLSL102;                 // espelha a chave LSL-102 na tela
ELSE
    // Modo manual: chaves vêm dos botões; H_T1 e TEMP_T2 são digitados pelo operador
    sLSL101 := MAN_LSL101;             // chave LSL-101 definida pelo operador
    sLSH101 := MAN_LSH101;             // chave LSH-101 definida pelo operador
    sLSL102 := MAN_LSL102;             // chave LSL-102 definida pelo operador
    H_T1 := LIMIT(0.0, H_T1, 100.0);   // mantém o nível digitado dentro de 0-100 %
    TEMP_T2 := LIMIT(0.0, TEMP_T2, 100.0);   // mantém a temperatura digitada dentro de 0-100 °C
END_IF

// --- Comandos de simulação do E3 (cada MUDANÇA de GVL_MB.cmdSim = um comando) ---
// código: 1..4 nível T1 = 5/30/60/95 %; 5..8 temperatura T2 = 25/40/60/90 °C;
//         9 alterna falha LT-101; 10 alterna falha TT-102; 11 reinicia a simulação
H1_ant := H_T1;   // níveis antes de qualquer forçamento (para conservar a água)
H2_ant := H_T2;
IF NOT sInitSim THEN                   // primeira varredura
    pSim := GVL_MB.cmdSim;      // primeira varredura: assume o valor atual (evita comando falso)
    sInitSim := TRUE;                  // não repete
END_IF
IF GVL_MB.cmdSim <> pSim THEN          // o E3 enviou um novo comando
    pSim := GVL_MB.cmdSim;             // guarda o valor para detectar o próximo
    codSim := WORD_TO_INT(GVL_MB.cmdSim MOD 100);   // MOD na WORD (sem sinal): evita codigo negativo se cmdSim > 32767
    CASE codSim OF
        1: H_T1 := 5.0;                // nível do T1 = 5 %
        2: H_T1 := 30.0;               // nível do T1 = 30 %
        3: H_T1 := 60.0;               // nível do T1 = 60 %
        4: H_T1 := 95.0;               // nível do T1 = 95 %
        5: TEMP_T2 := 25.0;            // temperatura do T2 = 25 °C
        6: TEMP_T2 := 40.0;            // temperatura do T2 = 40 °C
        7: TEMP_T2 := 60.0;            // temperatura do T2 = 60 °C
        8: TEMP_T2 := 90.0;            // temperatura do T2 = 90 °C
        9: SIM_FALHA_LT := NOT SIM_FALHA_LT;   // alterna a falha do LT-101
        10: SIM_FALHA_TT := NOT SIM_FALHA_TT;  // alterna a falha do TT-102
        11: RESET_SIM := TRUE; SIM_FALHA_LT := FALSE; SIM_FALHA_TT := FALSE; SIM_FALHA_VFD := FALSE;   // reinicia tudo
    END_CASE
END_IF

// Conservação de água: forçar o T1 a ENCHER tira a água do T2 (só enche com a água disponível);
// forçar o T1 a ESVAZIAR só perde água (vazamento) - o T2 nunca ganha água sozinho.
IF NOT MODO_MANUAL AND (H_T1 > H1_ant) THEN       // T1 foi forçado a encher
    H_T1 := MIN(H_T1, H1_ant + H2_ant);           // limita à água total disponível
    H_T2 := LIMIT(0.0, H2_ant - (H_T1 - H1_ant), 100.0);   // retira do T2 o que entrou no T1
END_IF

// --- Entradas digitais do CLP geradas pelas chaves simuladas ---
PLC_PRG.LSL_101 := sLSL101;            // entrega LSL-101 ao controle
PLC_PRG.LSH_101 := sLSH101;            // entrega LSH-101 ao controle
PLC_PRG.LSL_102 := sLSL102;            // entrega LSL-102 ao controle

// --- Sinais analógicos brutos (inverso do FC_Scale, usando a faixa da GVL) ---
rawSpan := INT_TO_REAL(GVL.LT_RAW_MAX) - INT_TO_REAL(GVL.LT_RAW_MIN);   // amplitude bruta do LT-101
// converte o nível (%) em contagens do transmissor e entrega ao controle
PLC_PRG.LT_101 := REAL_TO_INT(INT_TO_REAL(GVL.LT_RAW_MIN) + (H_T1 - GVL.LT_ENG_MIN) / (GVL.LT_ENG_MAX - GVL.LT_ENG_MIN) * rawSpan);

rawSpan := INT_TO_REAL(GVL.TT_RAW_MAX) - INT_TO_REAL(GVL.TT_RAW_MIN);   // amplitude bruta do TT-102
// converte a temperatura (°C) em contagens do transmissor e entrega ao controle
PLC_PRG.TT_102 := REAL_TO_INT(INT_TO_REAL(GVL.TT_RAW_MIN) + (TEMP_T2 - GVL.TT_ENG_MIN) / (GVL.TT_ENG_MAX - GVL.TT_ENG_MIN) * rawSpan);

// --- V2: textos de estado para a tela ---
IF PLC_PRG.M_SISTEMA THEN TXT_SISTEMA := 'SISTEMA: LIGADO'; ELSE TXT_SISTEMA := 'SISTEMA: DESLIGADO'; END_IF   // estado do sistema
IF PLC_PRG.AUTO THEN TXT_MODO := 'MODO AUTO'; ELSE TXT_MODO := 'MODO MAN.'; END_IF          // modo de operação
IF MODO_MANUAL THEN TXT_SENS := 'SENS MAN.'; ELSE TXT_SENS := 'SENS AUTO'; END_IF           // modo dos sensores
IF PLC_PRG.FV_102 THEN TXT_FV := 'FV: ABERTA'; ELSE TXT_FV := 'FV: FECHADA'; END_IF         // estado da válvula
IF PLC_PRG.AE_001 THEN TXT_AE := 'AE: LIGADO'; ELSE TXT_AE := 'AE: DESLIG.'; END_IF         // estado do aquecedor
IF PLC_PRG.B001 THEN TXT_B := 'B: LIGADA'; ELSE TXT_B := 'B: DESLIG.'; END_IF               // estado da bomba

// --- Inversor no máximo (100 % / frequência máxima): destaque verde em Vel e Freq ---
// Verde sempre que o inversor esta acionado (velocidade/frequencia > 0) e sem falha
VEL_MAX  := (NOT fbVFD.bFalha) AND (fbVFD.rVelPct > 0.1);     // velocidade > 0 e sem falha
FREQ_MAX := (NOT fbVFD.bFalha) AND (fbVFD.rFreqHz > 0.05);    // frequência > 0 e sem falha
// Cor do fundo (ARGB; valores simétricos em R/B): cinza padrão, verde claro no máximo
// Formato da cor (visu CODESYS): 16#AARRGGBB. Verde = RGB 128;255;0 (mesmo das demais caixas)
IF VEL_MAX THEN COR_VEL := 16#FF80FF00; ELSE COR_VEL := 16#FFE1E1E1; END_IF      // cor do campo Vel
IF FREQ_MAX THEN COR_FREQ := 16#FF80FF00; ELSE COR_FREQ := 16#FFE1E1E1; END_IF   // cor do campo Freq

// --- V2: sistema desligado (destaque do botao DESLIGA) ---
SIS_DESL := NOT PLC_PRG.M_SISTEMA;     // TRUE quando o sistema está desligado

// --- V2: falha de sensor (fio rompido) ---
IF SIM_FALHA_LT THEN PLC_PRG.LT_101 := 0; END_IF   // sinal bruto do LT-101 vai a zero
IF SIM_FALHA_TT THEN PLC_PRG.TT_102 := 0; END_IF   // sinal bruto do TT-102 vai a zero
END_PROGRAM
