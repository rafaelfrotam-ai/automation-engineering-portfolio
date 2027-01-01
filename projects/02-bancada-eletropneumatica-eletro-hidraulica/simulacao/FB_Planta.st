// Modelo dos cilindros, só para simulação. Chamado a cada 20 ms.
// Os tempos de curso são escolhidos, não medidos na bancada.
FUNCTION_BLOCK FB_Planta
VAR
	CURSO : REAL;     // quanto o cilindro anda em 20 ms
	PRESSAO : BOOL;
END_VAR

// 1) Partida ou troca de circuito: cilindros na posição inicial
IF NOT SIM.INICIADO OR (HIDR XOR SIM.HIDR_ANT) THEN
    SIM.POS_A := SEL(HIDR, 1.0, 0.0);
    SIM.POS_B := SEL(HIDR, 0.0, 1.0);
    SIM.VA_AVANCA := NOT HIDR;
    SIM.VB_AVANCA := HIDR;
    SIM.HIDR_ANT := HIDR;
    SIM.INICIADO := TRUE;
END_IF;

// 2) Válvulas. Duplo solenoide guarda a última posição; retorno por mola, não.
IF S1 XOR S2 THEN
    SIM.VA_AVANCA := SEL(HIDR, S2, S1);
END_IF;
IF NOT HIDR THEN
    SIM.VB_AVANCA := S3 AND NOT SIM.S3_ROMPIDO;
ELSIF S3 XOR S4 THEN
    SIM.VB_AVANCA := S4;
END_IF;

// 3) Cilindros. Só há pressão com o Y0 ligado e o relé de segurança armado.
PRESSAO := RELE_SEG AND Y0;
CURSO := SEL(HIDR, 0.02, 0.01);    // curso de 1,0 s na pneumática e 2,0 s na hidráulica
IF PRESSAO AND NOT SIM.TRAVA_A THEN
    SIM.POS_A := LIMIT(0.0, SIM.POS_A + SEL(SIM.VA_AVANCA, -CURSO, CURSO), 1.0);
END_IF;
IF (PRESSAO OR NOT HIDR) AND NOT SIM.TRAVA_B THEN    // na pneumática, a mola recua o B mesmo sem pressão
    SIM.POS_B := LIMIT(0.0, SIM.POS_B + SEL(PRESSAO AND SIM.VB_AVANCA, -CURSO, CURSO), 1.0);
END_IF;

// 4) Sensores, com os defeitos ligados pela lista de variáveis
A_REC := (SIM.POS_A < 0.005 OR SIM.P1_PRESO) AND NOT SIM.P1_MORTO;
A_AV  := (SIM.POS_A > 0.995 OR SIM.P2_PRESO) AND NOT SIM.P2_MORTO;
B_REC := (SIM.POS_B < 0.005 OR SIM.P3_PRESO) AND NOT SIM.P3_MORTO;
B_AV  := (SIM.POS_B > 0.995 OR SIM.P4_PRESO) AND NOT SIM.P4_MORTO;

END_FUNCTION_BLOCK
