PROGRAM PRG_Sequenciador
VAR
    TT_SP_OPER : REAL := 40.0;  // Temperatura ideal na T2 (°C) - ajustada na tela
    TEMPO_RECIRC : REAL := 30.0;  // Espera na recirculacao (s) - ajustada na tela (5 a 30 s)
    T_REC_S : DINT := 30;  // idem, em segundos inteiros
    TT_BANDA_PCT : REAL := 5.0;  // Histerese da temperatura (± % do setpoint)
    TT_SP_BAIXO : REAL;  // Liga o aquecedor abaixo disto (SP - 5 %)
    TT_SP_ALTO : REAL;  // Desliga o aquecedor acima disto (SP + 5 %)
    TT_SP_DESARME : REAL;  // Limite de sobretemperatura: desarma o sistema (SP + GVL.TEMP_DESARME_PCT, 15 %)
    TT_LIM_NOVO : REAL;  // Limite de sobretemperatura do setpoint atual (SP + 15 %)
    SINAL_OK : BOOL;  // sinais do LT-101 e do TT-102 validos (sem falha)
    ESTADO : INT;  // Passo do ciclo (0 parado)
    K : INT;  // Número da rodada de recirculação (0..4)
    P_T1 : ARRAY[0..4] OF REAL := [70.0, 64.0, 58.0, 54.0, 52.0];  // alvo de nível do T1 ao fim de cada envio da bomba
    F_T2 : ARRAY[0..4] OF REAL := [40.0, 44.0, 47.0, 49.0, 50.0];  // alvo de nível do T2 ao fim de cada descida por gravidade
    VEL_RND : ARRAY[0..4] OF REAL := [100.0, 40.0, 30.0, 25.0, 20.0];  // velocidade do inversor (%) em cada rodada (rodadas menores = ajuste fino)
    VEL_REF : REAL := 100.0;  // referência de velocidade enviada ao inversor
    ANT_BOMBA : REAL;  // antecipação: a bomba para antes do alvo por causa da rampa de desaceleração
    NIV_T1 : REAL;  // nível do T1 medido (%)
    NIV_T2 : REAL;  // nível do T2 (%)
    TEMP : REAL;  // temperatura medida no T2 (°C)
    SISTEMA_ON : BOOL;  // sistema ligado e em modo automático
    TEMP_OK : BOOL;  // temperatura dentro da faixa ideal (>= SP - 5 %)
    AQ_LAT : BOOL;  // histerese do aquecedor
    FV_QUER : BOOL;  // pedido de abertura da FV-102
    AQ_QUER : BOOL;  // pedido do aquecedor
    B_QUER : BOOL;  // pedido da bomba
    tEsp30 : TON;  // temporizador da espera da recirculação (estado 50)
    tEsp60 : TON;  // temporizador da espera de 1 minuto no equilíbrio (estado 90)
    FASE_AQUEC : BOOL;  // 1: enchimento inicial, aquecimento e ajuste de temperatura
    FASE_RECIRC : BOOL;  // 2: recirculação (bomba T2->T1 / gravidade T1->T2)
    FASE_EQUIL : BOOL;  // 3: equilibrado 50/50, aquecedor desligado
    ETAPA_TXT : STRING(80);  // texto do display da tela: etapa exata do ciclo
    SEG_ESP : DINT;  // segundos restantes nas esperas
    RND_TXT : STRING(8);  // número da rodada em texto
    SEG_TXT : STRING(8);  // segundos restantes em texto
    COR_AGUA_T1 : DWORD := 16#FF00FFFF;  // cor da agua do T1 (ciano frio -> vermelho claro na faixa ideal -> vermelho acima)
    COR_AGUA_T2 : DWORD := 16#FF00FFFF;  // cor da agua do T2
    ALM_NV_BAIXO : BOOL;  // alarme: bomba/aquecedor pedidos com T2 sem agua (LSL-102 aberto)
    COR_LSL102 : DWORD := 16#FFE1E1E1;  // cor do LSL-102: cinza normal; vermelho no alarme de nivel baixo
    TXT_TT : STRING(20);  // texto do display TT-102 (ERROR em falha do sensor)
    TT10 : DINT;  // temperatura x10 inteira (para formatar 1 casa decimal)
    COR_TT : DWORD := 16#FFFFFFFF;  // cor do display TT-102: branco fora da faixa; 3 tons de verde na faixa do setpoint
    T1_ROSA_OFF : BOOL := TRUE;  // esconde a camada rosa da agua do T1
    T1_VERM_OFF : BOOL := TRUE;  // esconde a camada vermelha da agua do T1
    T2_ROSA_OFF : BOOL := TRUE;  // esconde a camada rosa da agua do T2
    T2_VERM_OFF : BOOL := TRUE;  // esconde a camada vermelha da agua do T2
    AQ_LIGA : BOOL;  // pedido do aquecedor entregue ao ladder
    tEtapa : TON;  // supervisao do tempo da etapa
    PT_ETAPA : TIME;  // prazo da etapa atual
    EST_ANT : INT;  // etapa na varredura anterior
    FALHA_ETAPA : BOOL;  // etapa fora do tempo (memoria, limpa no RECONHECE)
    PAUSA : BOOL;  // ciclo congelado (inversor, etapa fora do tempo, falta de agua ou temperatura travada)
    tFaltaAgua : TON;  // filtro da falta de agua (1 s)
    FALTA_AGUA : BOOL;  // falta de agua no T2 durante o ciclo (memoria, limpa no RECONHECE)
    TEMP_REF : REAL;  // temperatura de referencia para saber se a leitura muda (°C)
    tTempFixa : TON;  // tempo com o aquecedor ligado e a leitura parada (60 s)
    FALHA_TEMP : BOOL;  // temperatura nao muda com o aquecedor ligado (memoria, limpa no RECONHECE)
END_VAR

// ---- Setpoint e faixa de histerese ----
TT_SP_OPER  := LIMIT(30.0, TT_SP_OPER, 70.0);                    // limita o setpoint do operador a 30-70 °C
TT_SP_BAIXO := TT_SP_OPER * (1.0 - TT_BANDA_PCT / 100.0);        // limite inferior da faixa (SP - 5 %)
TT_SP_ALTO  := TT_SP_OPER * (1.0 + TT_BANDA_PCT / 100.0);        // limite superior da faixa (SP + 5 %)
TT_LIM_NOVO := TT_SP_OPER * (1.0 + GVL.TEMP_DESARME_PCT / 100.0);  // limite de sobretemperatura do setpoint atual (SP + 15 %)
// ao baixar o setpoint com a agua quente, o limite desce junto com a agua (evita desarme falso) e nunca volta a subir:
// se a temperatura subir de novo antes de entrar na nova faixa, desarma
IF TT_LIM_NOVO >= TT_SP_DESARME THEN
    TT_SP_DESARME := TT_LIM_NOVO;                                // setpoint igual ou maior: vale na hora
ELSIF NOT PLC_PRG.FALHA_TT THEN                                  // com o TT-102 em falha o limite fica parado
    TT_SP_DESARME := MAX(TT_LIM_NOVO, MIN(TT_SP_DESARME, PLC_PRG.TT_102_PV + TT_LIM_NOVO - TT_SP_OPER));   // usado no alarme do PLC_PRG
END_IF

// ---- Leituras do processo ----
NIV_T1 := PLC_PRG.LT_101_PV;                                     // nível do T1 vindo do transmissor escalonado
NIV_T2 := PRG_Plant.H_T2;                                        // nível do T2 vindo do modelo da planta (simulação)
TEMP   := PLC_PRG.TT_102_PV;                                     // temperatura do T2 vinda do transmissor escalonado
SISTEMA_ON := PLC_PRG.M_SISTEMA AND PLC_PRG.AUTO;                // o ciclo só roda com sistema ligado e em AUTO
TEMP_OK := TEMP >= TT_SP_BAIXO;                                  // temperatura já atingiu a faixa ideal

// ---- Histerese do aquecedor ----
SINAL_OK := NOT (PLC_PRG.FALHA_LT OR PLC_PRG.FALHA_TT);          // sinais do LT-101 e do TT-102 validos
IF SINAL_OK AND (TEMP <= TT_SP_BAIXO) THEN                       // abaixo da faixa
    AQ_LAT := TRUE;                                              // liga a memória do aquecedor
ELSIF SINAL_OK AND (TEMP >= TT_SP_ALTO) THEN                     // acima da faixa
    AQ_LAT := FALSE;                                             // desliga a memória do aquecedor
END_IF                                                           // com sinal invalido a memoria nao muda

// ---- supervisao do tempo de cada etapa ----
// Se uma etapa nao termina no prazo (bomba sem vazao, valvula travada, aquecedor queimado), pausa o ciclo e avisa
IF (ESTADO = 10) OR (ESTADO = 40) THEN
    PT_ETAPA := T#60S;                                           // etapas de nivel: normal ate 10 s
ELSE
    PT_ETAPA := T#600S;                                          // etapas de aquecimento: normal ate 180 s
END_IF
tEtapa(IN := SISTEMA_ON AND (NOT PAUSA) AND (ESTADO = EST_ANT) AND (ESTADO > 0) AND (ESTADO <> 50) AND (ESTADO <> 90), PT := PT_ETAPA);
EST_ANT := ESTADO;                                               // guarda a etapa para detectar a troca
IF tEtapa.Q THEN                                                 // prazo estourado
    FALHA_ETAPA := TRUE;                                         // memoriza
ELSIF PLC_PRG.B_ACK THEN                                         // RECONHECE limpa e a etapa tenta de novo
    FALHA_ETAPA := FALSE;
END_IF

// ---- falta de agua no T2 durante o ciclo ----
// Da etapa 30 em diante o T2 sempre tem agua acima da LSL-102. Se a chave abrir por 1 s, a agua sumiu: pausa e avisa
tFaltaAgua(IN := SISTEMA_ON AND (ESTADO >= 30) AND NOT PLC_PRG.LSL_102, PT := T#1S);
IF tFaltaAgua.Q THEN                                             // falta de agua confirmada
    FALTA_AGUA := TRUE;                                          // memoriza
ELSIF PLC_PRG.B_ACK AND (PLC_PRG.LSL_102 OR (ESTADO < 30)) THEN  // so limpa com a agua de volta ou com o ciclo no inicio
    FALTA_AGUA := FALSE;
END_IF

// ---- temperatura parada com o aquecedor ligado (sensor travado ou aquecedor sem potencia) ----
IF NOT PLC_PRG.AE_001 OR (TEMP > TT_SP_ALTO) OR (ABS(TEMP - TEMP_REF) >= 0.2) THEN
    TEMP_REF := TEMP;                                            // a leitura mudou, ou nao ha aquecimento: nova referencia
    tTempFixa(IN := FALSE, PT := T#60S);                         // recomeca a contagem
ELSE
    tTempFixa(IN := TRUE, PT := T#60S);                          // conta o tempo com a leitura parada
END_IF
IF tTempFixa.Q THEN                                              // 60 s sem mudar 0,2 °C
    FALHA_TEMP := TRUE;                                          // memoriza
ELSIF PLC_PRG.B_ACK THEN                                         // RECONHECE limpa e tenta de novo
    FALHA_TEMP := FALSE;
END_IF
IF FALHA_TEMP THEN PLC_PRG.CMD_AE := FALSE; END_IF               // em MANUAL tambem desliga o aquecedor

PAUSA := PRG_Plant.fbVFD.bFalha OR FALHA_ETAPA OR FALTA_AGUA OR FALHA_TEMP;   // ciclo congelado: nem estados nem tempos avancam

// ---- Tempo de espera da recirculação ----
TEMPO_RECIRC := LIMIT(5.0, TEMPO_RECIRC, 30.0);                  // limita o tempo ajustado a 5-30 s
T_REC_S := REAL_TO_DINT(TEMPO_RECIRC);                           // converte para segundos inteiros
tEsp30(IN := (ESTADO = 50) AND (NOT PAUSA), PT := DINT_TO_TIME(T_REC_S * 1000)); // conta o tempo enquanto estiver no estado 50
tEsp60(IN := (ESTADO = 90) AND (NOT PAUSA), PT := T#60S);                        // conta 60 s enquanto estiver no estado 90

// ---- Partida / parada do ciclo ----
IF NOT SISTEMA_ON THEN                                           // sistema desligado ou em manual
    ESTADO := 0;                                                 // volta ao estado parado
    K := 0;                                                      // zera a rodada
ELSIF ESTADO = 0 THEN                                            // sistema ligado e ainda parado
    ESTADO := 10;                                                // inicia o ciclo pelo enchimento
END_IF

K := LIMIT(0, K, 4);   // protecao do indice dos vetores (K so vale 0..4)
VEL_REF   := VEL_RND[K];                                         // velocidade do inversor da rodada atual
ANT_BOMBA := 10.0 * (VEL_REF / 100.0) * (VEL_REF / 100.0);       // antecipação da parada da bomba (cresce com a velocidade)

// ---- Pedidos zerados a cada ciclo; o estado ativo liga só o que precisa ----
FV_QUER := FALSE;                                                // sem pedido da válvula
AQ_QUER := FALSE;                                                // sem pedido do aquecedor
B_QUER  := FALSE;                                                // sem pedido da bomba

IF SINAL_OK AND NOT PAUSA THEN                                   // em pausa ou com sinal invalido o estado fica congelado
CASE ESTADO OF
    10: // enche o T2 até 20 % (mínimo para ligar o aquecedor)
        FV_QUER := NIV_T2 < 20.0;                                // abre a FV enquanto T2 < 20 %
        IF NIV_T2 >= 20.0 THEN ESTADO := 20; END_IF              // T2 com 20 %: passa a aquecer

    20: // aquece com o T2 entre 20 e 30 %
        FV_QUER := NIV_T2 < 30.0;                                // continua enchendo até 30 %
        AQ_QUER := AQ_LAT;                                       // aquecedor segue a histerese
        IF TEMP_OK THEN ESTADO := 30; END_IF                     // temperatura na faixa: segue para o estado 30

    30: // aquecido: puxa mais água até 70 % no T2; aquecedor mantém a temperatura
        FV_QUER := NIV_T2 < 70.0;                                // enche o T2 até 70 %
        AQ_QUER := AQ_LAT;                                       // mantém a temperatura
        IF (NIV_T2 >= 70.0) AND TEMP_OK THEN                     // T2 cheio e quente
            K := 0;                                              // começa na rodada 1
            ESTADO := 40;                                        // inicia a recirculação
        END_IF

    35: // ajuste de temperatura antes de uma nova volta do ciclo
        AQ_QUER := AQ_LAT;                                       // aquece conforme a histerese
        IF TEMP_OK THEN                                          // temperatura na faixa
            K := 0;                                              // reinicia as rodadas
            ESTADO := 40;                                        // nova volta de recirculação
        END_IF

    40: // aquecedor desligado, bomba envia água quente do T2 para o T1
        B_QUER := TRUE;                                          // pede a bomba
        // para ao atingir o alvo do T1 (com antecipação) ou se o T2 ficar sem água (LSL-102)
        IF (NIV_T1 >= P_T1[K] - ANT_BOMBA) OR (NOT PLC_PRG.LSL_102) THEN ESTADO := 50; END_IF

    50: // aguarda TEMPO_RECIRC (5 a 30 s, ajustado na tela)
        AQ_QUER := AQ_LAT;                                       // mantém a temperatura durante a espera
        IF tEsp30.Q THEN ESTADO := 60; END_IF                    // tempo cumprido: libera a água para o T2

    60: // o T1 libera água para o T2 por gravidade até o alvo; religa o aquecedor se preciso
        FV_QUER := NIV_T2 < F_T2[K];                             // abre a FV até o alvo do T2 da rodada
        AQ_QUER := AQ_LAT;                                       // mantém a temperatura
        // alvo atingido (ou T1 quase vazio) com temperatura ok: fecha a rodada
        IF ((NIV_T2 >= F_T2[K]) OR (NIV_T1 <= 12.0)) AND TEMP_OK THEN
            IF K >= 4 THEN                                       // última rodada concluída
                ESTADO := 80;                                    // vai ao ajuste final
            ELSE
                K := K + 1;                                      // próxima rodada
                ESTADO := 40;                                    // novo envio pela bomba
            END_IF
        END_IF

    80: // ajuste final: niveis em 50 %, aquecedor liga ate a temperatura chegar no setpoint (-1 %)
        AQ_QUER := TEMP < TT_SP_OPER * 0.99;                     // aquece até chegar a 99 % do setpoint
        IF TEMP >= TT_SP_OPER * 0.99 THEN ESTADO := 90; END_IF   // atingiu: vai ao equilíbrio

    90: // T1 = T2 = 50 %, aquecedor desligado; aguarda 1 minuto para recomeçar
        IF tEsp60.Q THEN ESTADO := 35; END_IF                    // passado 1 min: nova volta do ciclo
END_CASE
END_IF

// ---- Indicadores de fase para a tela ----
FASE_AQUEC  := (ESTADO = 10) OR (ESTADO = 20) OR (ESTADO = 30) OR (ESTADO = 35);   // fase 1
FASE_RECIRC := (ESTADO = 40) OR (ESTADO = 50) OR (ESTADO = 60) OR (ESTADO = 80);   // fase 2
FASE_EQUIL  := (ESTADO = 90);                                                       // fase 3

// Cor da agua: abaixo da faixa ideal = ciano; na faixa ideal (SP -5 % .. SP +5 %) = vermelho claro; acima = vermelho
IF PRG_Plant.TEMP_T2 > TT_SP_ALTO THEN                           // T2 acima da faixa
    COR_AGUA_T2 := 16#FFFF0000;                                  // vermelho
ELSIF PRG_Plant.TEMP_T2 >= TT_SP_BAIXO THEN                      // T2 na faixa ideal
    COR_AGUA_T2 := 16#FFFF9696;                                  // vermelho claro (rosa)
ELSE                                                             // T2 abaixo da faixa
    COR_AGUA_T2 := 16#FF00FFFF;                                  // ciano (água fria)
END_IF
IF PRG_Plant.TEMP_T1 > TT_SP_ALTO THEN                           // T1 acima da faixa
    COR_AGUA_T1 := 16#FFFF0000;                                  // vermelho
ELSIF PRG_Plant.TEMP_T1 >= TT_SP_BAIXO THEN                      // T1 na faixa ideal
    COR_AGUA_T1 := 16#FFFF9696;                                  // vermelho claro (rosa)
ELSE                                                             // T1 abaixo da faixa
    COR_AGUA_T1 := 16#FF00FFFF;                                  // ciano (água fria)
END_IF

// Depois de aquecida, a agua do T2 nao volta a ficar azul na recirculacao (a mistura com a agua fria baixa a temperatura)
IF (FASE_RECIRC OR FASE_EQUIL) AND (COR_AGUA_T2 = 16#FF00FFFF) THEN
    COR_AGUA_T2 := 16#FFFF9696;                                  // mantém a cor de água aquecida
END_IF
// No equilibrio (fase 3) a agua do T1 e do T2 tem a mesma cor (levemente avermelhada)
IF FASE_EQUIL THEN
    COR_AGUA_T1 := COR_AGUA_T2;                                  // T1 recebe a mesma cor do T2
END_IF
// Camadas de cor da agua na tela (TRUE = camada escondida): rosa = faixa ideal, vermelho = acima
// T1: tom fraco assim que passa de 50 % na recirculacao (agua vinda do T2); tom forte (igual ao T2) no equilibrio
T1_ROSA_OFF := NOT ((PRG_Plant.TEMP_T1 >= TT_SP_BAIXO) OR ((FASE_RECIRC OR FASE_EQUIL) AND (NIV_T1 > 50.0)));   // mostra a camada rosa do T1
T1_VERM_OFF := NOT (FASE_EQUIL OR (PRG_Plant.TEMP_T1 > TT_SP_ALTO));                                           // mostra a camada vermelha do T1
T2_ROSA_OFF := COR_AGUA_T2 = 16#FF00FFFF;                        // esconde a rosa só se a água do T2 é ciano
T2_VERM_OFF := COR_AGUA_T2 <> 16#FFFF0000;                       // esconde a vermelha se não é vermelho

// Display TT-102: verde do STATUS no setpoint (+-1 %), verde mais claro de SP-5 % ate SP-1 %,
// verde mais escuro de SP+1 % ate SP+5 %; fora da faixa fica cinza (cor normal)
IF (TEMP >= TT_SP_OPER * 0.99) AND (TEMP <= TT_SP_OPER * 1.01) THEN
    COR_TT := 16#FF80FF00;          // verde exato (mesmo dos indicadores de STATUS)
ELSIF (TEMP >= TT_SP_BAIXO) AND (TEMP < TT_SP_OPER * 0.99) THEN
    COR_TT := 16#FFC8FF96;          // verde mais claro (abaixo do setpoint)
ELSIF (TEMP > TT_SP_OPER * 1.01) AND (TEMP <= TT_SP_ALTO) THEN
    COR_TT := 16#FF5AC300;          // verde mais escuro (acima do setpoint)
ELSE
    COR_TT := 16#FFFFFFFF;          // fora da faixa: branco
END_IF

// Display TT-102: falha do sensor mostra ERROR; senao temperatura com 1 casa decimal
IF PLC_PRG.FALHA_TT THEN                                         // transmissor em falha
    TXT_TT := 'TT-102: ERROR';                                   // mostra ERROR
ELSE
    TT10 := REAL_TO_DINT(MAX(0.0, TEMP) * 10.0);                 // temperatura x10 inteira
    // monta o texto "TT-102: 40.0 °C" a partir da parte inteira e da casa decimal
    TXT_TT := CONCAT('TT-102: ', CONCAT(DINT_TO_STRING(TT10 / 10), CONCAT('.', CONCAT(DINT_TO_STRING(TT10 MOD 10), ' °C'))));
END_IF

// Texto do display (sem acentos para compatibilidade com a visualizacao)
RND_TXT := INT_TO_STRING(K + 1);                                 // rodada exibida (1 a 5)
SEG_ESP := 0;                                                    // zera os segundos restantes
IF ESTADO = 50 THEN                                              // espera da recirculação
    SEG_ESP := MAX(0, T_REC_S - TIME_TO_DINT(tEsp30.ET) / 1000); // segundos que faltam
ELSIF ESTADO = 90 THEN                                           // espera do equilíbrio
    SEG_ESP := MAX(0, 60 - TIME_TO_DINT(tEsp60.ET) / 1000);      // segundos que faltam de 60
END_IF
SEG_TXT := DINT_TO_STRING(SEG_ESP);                              // segundos restantes em texto

CASE ESTADO OF                                                   // texto da etapa atual para a tela
    0:  ETAPA_TXT := 'PARADO - aguardando LIGA / modo AUTO';
    10: ETAPA_TXT := '1 AQUECIMENTO: enchendo T2 ate 20%';
    20: ETAPA_TXT := '1 AQUECIMENTO: aquecendo T2 (enchendo ate 30%)';
    30: ETAPA_TXT := '1 AQUECIMENTO: enchendo T2 ate 70%';
    35: ETAPA_TXT := '1 AQUECIMENTO: ajustando temperatura (nova volta)';
    40: ETAPA_TXT := CONCAT('2 RECIRCULACAO: bomba T2 -> T1 (rodada ', CONCAT(RND_TXT, '/5)'));
    50: ETAPA_TXT := CONCAT('2 RECIRCULACAO: aguardando, faltam ', CONCAT(SEG_TXT, ' s'));
    60: ETAPA_TXT := CONCAT('2 RECIRCULACAO: T1 -> T2 por gravidade (rodada ', CONCAT(RND_TXT, '/5)'));
    80: ETAPA_TXT := '2 RECIRCULACAO: ajuste final da temperatura no setpoint';
    90: ETAPA_TXT := CONCAT('3 EQUILIBRIO: T1=T2=50%, recomeca em ', CONCAT(SEG_TXT, ' s'));
ELSE
    ETAPA_TXT := '';                                             // estado desconhecido: texto vazio
END_CASE
IF AQ_QUER THEN                                                  // aquecedor pedido
    ETAPA_TXT := CONCAT(ETAPA_TXT, ' | aquecedor LIGADO');       // acrescenta o aviso ao texto
END_IF

// Pausa: com o inversor em falha ou etapa fora do prazo, nenhuma saida e pedida em AUTO
// (em MANUAL a bomba tambem nao parte com o inversor em falha: rede 17 do PLC_PRG)
IF PAUSA THEN
    B_QUER  := FALSE;                                            // não pede a bomba
    FV_QUER := FALSE;                                            // válvula fecha
    AQ_QUER := FALSE;                                            // não pede o aquecedor
    IF PRG_Plant.fbVFD.bFalha THEN
        ETAPA_TXT := 'CICLO PAUSADO - FALHA DO INVERSOR';        // avisa na tela
    ELSIF FALTA_AGUA THEN
        ETAPA_TXT := 'CICLO PAUSADO - FALTA DE AGUA NO T2: VERIFICAR E RECONHECER';
    ELSIF FALHA_TEMP THEN
        ETAPA_TXT := 'PAUSADO - TEMPERATURA NAO MUDA: VERIFICAR SENSOR E AQUECEDOR';
    ELSE
        ETAPA_TXT := 'CICLO PAUSADO - ETAPA FORA DO TEMPO: VERIFICAR E RECONHECER';
    END_IF
END_IF

// Alarme de nivel baixo no T2: bomba (AUTO ou manual) ou aquecedor manual pedidos sem agua no T2 (LSL-102)
ALM_NV_BAIXO := ((PLC_PRG.AUTO AND B_QUER) OR ((NOT PLC_PRG.AUTO) AND (PLC_PRG.CMD_B OR PLC_PRG.CMD_AE)))
                AND NOT PLC_PRG.LSL_102 OR FALTA_AGUA;
IF ALM_NV_BAIXO THEN                                             // alarme ativo
    COR_LSL102 := 16#FFFF0000;                                   // LSL-102 fica vermelho
ELSE
    COR_LSL102 := 16#FFE1E1E1;                                   // LSL-102 cinza normal
END_IF

// Pedido do aquecedor para o ladder (FV_QUER e B_QUER tambem sao lidos direto pelo ladder).
// Alarme de nivel alto do T1 removido (travava a partida); o alarme fica so no LSL-102.
AQ_LIGA := AQ_QUER;                                              // entrega o pedido do aquecedor ao ladder
END_PROGRAM
