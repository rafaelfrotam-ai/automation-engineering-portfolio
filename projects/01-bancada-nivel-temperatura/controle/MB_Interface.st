PROGRAM MB_Interface
VAR
    bInit : BOOL;  // TRUE depois da primeira varredura
    tStart : TON;  // estendem o pulso de LIGA/DESLIGA/RECONHECE (500 ms)
    tStop : TON;  // estendem o pulso de LIGA/DESLIGA/RECONHECE (500 ms)
    tAck : TON;  // estendem o pulso de LIGA/DESLIGA/RECONHECE (500 ms)
    pStart : BOOL;  // valor anterior da bobina
    pStop : BOOL;  // valor anterior da bobina
    pAck : BOOL;  // valor anterior da bobina
    pAuto : BOOL;  // valor anterior da bobina
    pFV : BOOL;  // valor anterior da bobina
    pAE : BOOL;  // valor anterior da bobina
    pB : BOOL;  // valor anterior da bobina
    eStart : BOOL;  // houve mudanca na bobina
    eStop : BOOL;  // houve mudanca na bobina
    eAck : BOOL;  // houve mudanca na bobina
    eAuto : BOOL;  // houve mudanca na bobina
    eFV : BOOL;  // houve mudanca na bobina
    eAE : BOOL;  // houve mudanca na bobina
    eB : BOOL;  // houve mudanca na bobina
END_VAR

// ---- Comandos: cada MUDANCA de valor da bobina (0->1 ou 1->0) e um comando ----
// O E3 inverte a bobina a cada clique; o CLP detecta a mudanca.
// (O CLP nao consegue limpar a bobina: ela vem do mestre Modbus.)
IF NOT bInit THEN                                      // so na primeira varredura
    // assume o valor atual como referencia (evita comando falso na partida)
    pStart := GVL_MB.cmdStart; pStop := GVL_MB.cmdStop; pAck := GVL_MB.cmdAck;
    pAuto := GVL_MB.cmdAuto; pFV := GVL_MB.cmdFV; pAE := GVL_MB.cmdAE; pB := GVL_MB.cmdB;
    bInit := TRUE;                                     // nao repete a inicializacao
END_IF

// Deteccao de mudanca: compara a bobina atual com a anterior e guarda o valor atual
eStart := GVL_MB.cmdStart <> pStart;  pStart := GVL_MB.cmdStart;   // LIGA
eStop  := GVL_MB.cmdStop  <> pStop;   pStop  := GVL_MB.cmdStop;    // DESLIGA
eAck   := GVL_MB.cmdAck   <> pAck;    pAck   := GVL_MB.cmdAck;     // RECONHECE
eAuto  := GVL_MB.cmdAuto  <> pAuto;   pAuto  := GVL_MB.cmdAuto;    // AUTO/MANUAL
eFV    := GVL_MB.cmdFV    <> pFV;     pFV    := GVL_MB.cmdFV;      // valvula FV-102 manual
eAE    := GVL_MB.cmdAE    <> pAE;     pAE    := GVL_MB.cmdAE;      // aquecedor AE-001 manual
eB     := GVL_MB.cmdB     <> pB;      pB     := GVL_MB.cmdB;       // bomba B001 manual

// Temporizadores de 500 ms: mantem o pulso ativo por tempo suficiente para o ladder enxergar
tStart(IN := eStart OR (tStart.IN AND NOT tStart.Q), PT := T#500MS);   // pulso do LIGA
tStop(IN := eStop OR (tStop.IN AND NOT tStop.Q), PT := T#500MS);       // pulso do DESLIGA
tAck(IN := eAck OR (tAck.IN AND NOT tAck.Q), PT := T#500MS);           // pulso do RECONHECE

// pulso em B_* so e escrito quando ha comando Modbus ativo (nao sobrescreve a visualizacao)
IF tStart.IN THEN PLC_PRG.B_START := TRUE; END_IF      // inicia o pulso de LIGA
IF tStart.Q THEN PLC_PRG.B_START := FALSE; END_IF      // termina o pulso apos 500 ms
IF tStop.IN THEN PLC_PRG.B_STOP := TRUE; END_IF        // inicia o pulso de DESLIGA
IF tStop.Q THEN PLC_PRG.B_STOP := FALSE; END_IF        // termina o pulso de DESLIGA
IF tAck.IN THEN PLC_PRG.B_ACK := TRUE; END_IF          // inicia o pulso de RECONHECE
IF tAck.Q THEN PLC_PRG.B_ACK := FALSE; END_IF          // termina o pulso de RECONHECE

IF eAuto THEN PLC_PRG.AUTO := NOT PLC_PRG.AUTO; END_IF           // alterna automatico/manual
IF eFV THEN PLC_PRG.CMD_FV := NOT PLC_PRG.CMD_FV; END_IF         // alterna comando manual da FV-102
IF eAE THEN PLC_PRG.CMD_AE := NOT PLC_PRG.CMD_AE; END_IF         // alterna comando manual do aquecedor
IF eB THEN PLC_PRG.CMD_B := NOT PLC_PRG.CMD_B; END_IF            // alterna comando manual da bomba

// Em AUTO os comandos manuais nao valem: zera-os, para a passagem AUTO -> MANUAL comecar tudo desligado
// (cliques em AUTO, vindos do E3 ou da visualizacao, tambem sao descartados aqui)
IF PLC_PRG.AUTO OR NOT PLC_PRG.M_SISTEMA THEN          // com o sistema desligado o comando manual nao fica armado
    PLC_PRG.CMD_FV := FALSE;                           // valvula FV-102 manual
    PLC_PRG.CMD_AE := FALSE;                           // aquecedor AE-001 manual
    PLC_PRG.CMD_B  := FALSE;                           // bomba B001 manual
END_IF

// ---- Estados para o E3 (entradas discretas Modbus) ----
GVL_MB.stSistema := PLC_PRG.M_SISTEMA;        // 0: sistema ligado
GVL_MB.stFV      := PLC_PRG.FV_102;           // 1: valvula FV-102 aberta
GVL_MB.stAE      := PLC_PRG.AE_001;           // 2: aquecedor ligado
GVL_MB.stB       := PLC_PRG.B001;             // 3: bomba ligada
GVL_MB.stAlarme  := PLC_PRG.ALARME;           // 4: alarme geral
GVL_MB.stAlmNiv  := FALSE;   // 5: reservado (alarme de nivel alto removido); mantem o endereco Modbus do E3
GVL_MB.stAlmTemp := PLC_PRG.ALM_SOBRETEMP;    // 6: alarme de sobretemperatura
GVL_MB.stFalhaLT := PLC_PRG.FALHA_LT;         // 7: falha do transmissor de nivel
GVL_MB.stFalhaTT := PLC_PRG.FALHA_TT;         // 8: falha do transmissor de temperatura
GVL_MB.stAuto    := PLC_PRG.AUTO;             // 9: modo automatico
GVL_MB.stCmdFV   := PLC_PRG.CMD_FV;           // 10: comando manual da FV ativo
GVL_MB.stCmdAE   := PLC_PRG.CMD_AE;           // 11: comando manual do aquecedor ativo
GVL_MB.stCmdB    := PLC_PRG.CMD_B;            // 12: comando manual da bomba ativo
GVL_MB.stLSH101  := PLC_PRG.LSH_101;          // 13: chave de nivel alto T1
GVL_MB.stLSL101  := PLC_PRG.LSL_101;          // 14: chave de nivel baixo T1
GVL_MB.stLSL102  := PLC_PRG.LSL_102;          // 15: chave de nivel baixo T2

// ---- Analogicos para o E3 (registradores de entrada) ----
GVL_MB.wNivelX10 := REAL_TO_WORD(LIMIT(0.0, PLC_PRG.LT_101_PV, 100.0) * 10.0);   // reg 1: nivel % x10 (0-100 %)
GVL_MB.wTempX10  := REAL_TO_WORD(LIMIT(0.0, PLC_PRG.TT_102_PV, 200.0) * 10.0);   // reg 2: temperatura C x10
GVL_MB.wLtRaw    := INT_TO_WORD(PLC_PRG.LT_101);                                 // reg 3: LT-101 bruto
GVL_MB.wTtRaw    := INT_TO_WORD(PLC_PRG.TT_102);                                 // reg 4: TT-102 bruto

// ---- Diagnostico para o E3 (registrador de entrada 5) ----
// byte baixo = ESTADO do ciclo (0..90); bits 8..12 = falhas (ao vivo, nao retidas)
GVL_MB.wDiag := INT_TO_WORD(PRG_Sequenciador.ESTADO)                       // byte baixo: passo do ciclo
    OR SHL(BOOL_TO_WORD(PRG_Plant.fbVFD.bFalha), 8)                        // bit 8: falha do inversor
    OR SHL(BOOL_TO_WORD(PRG_Sequenciador.ALM_NV_BAIXO), 9)                 // bit 9: nivel baixo no T2
    OR SHL(BOOL_TO_WORD(PLC_PRG.FALHA_LT), 10)                             // bit 10: falha LT-101
    OR SHL(BOOL_TO_WORD(PLC_PRG.FALHA_TT OR PRG_Sequenciador.FALHA_TEMP), 11)   // bit 11: falha TT-102 (sem sinal ou leitura travada)
    OR SHL(BOOL_TO_WORD(PRG_Sequenciador.FALHA_ETAPA), 12);                // bit 12: etapa fora do tempo
END_PROGRAM
