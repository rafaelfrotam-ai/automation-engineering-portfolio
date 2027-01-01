FUNCTION_BLOCK FB_Optidrive_Sim
VAR_INPUT
    bRun : BOOL;  // comando de marcha (saída B001 do CLP)
    bReset : BOOL;  // reset de falha (botão RECONHECE)
    bFalhaSim : BOOL;  // injeta falha do inversor (ensaio)
    rRefPct : REAL;  // referência de velocidade (% da frequência máxima)
    rDt : REAL;  // tempo de ciclo simulado (s)
    rTAcel : REAL;  // rampa de aceleração: tempo de 0 a 100 % (s)
    rTDesacel : REAL;  // rampa de desaceleração: tempo de 100 a 0 % (s)
    rFreqMax : REAL;  // frequência máxima (Hz)
END_VAR
VAR_OUTPUT
    rVelPct : REAL;  // velocidade real (%)
    rFreqHz : REAL;  // frequência de saída (Hz)
    bFalha : BOOL;  // inversor em falha (memória)
    iEstado : INT;  // 0 parado, 1 acelerando, 2 em regime, 3 desacelerando, 4 falha
END_VAR
VAR
    rAlvo : REAL;  // velocidade alvo atual (%): referência se em marcha, 0 se parado/falha
    rPasso : REAL;  // variação de velocidade permitida neste ciclo (%)
END_VAR

// Falha com memória: só sai com reset e sem a falha injetada
IF bFalhaSim THEN                                    // falha injetada pelo operador
    bFalha := TRUE;                                  // liga a falha e mantém (memória)
ELSIF bReset THEN                                    // sem falha injetada, o reset limpa
    bFalha := FALSE;                                 // apaga a falha
END_IF

// Velocidade alvo
IF bRun AND NOT bFalha THEN                          // marcha comandada e inversor sem falha
    rAlvo := LIMIT(0.0, rRefPct, 100.0);             // alvo = referência limitada a 0-100 %
ELSE                                                 // parado ou em falha
    rAlvo := 0.0;                                    // alvo é parar
END_IF

// Rampas (em falha o inversor também desacelera pela rampa: simplificação)
IF rVelPct < rAlvo THEN                              // abaixo do alvo: acelera
    rPasso := 100.0 / MAX(rTAcel, 0.1) * rDt;        // passo por ciclo = 100 % / tempo de rampa * dt
    rVelPct := MIN(rVelPct + rPasso, rAlvo);         // sobe sem ultrapassar o alvo
ELSIF rVelPct > rAlvo THEN                           // acima do alvo: desacelera
    rPasso := 100.0 / MAX(rTDesacel, 0.1) * rDt;     // passo por ciclo da rampa de descida
    rVelPct := MAX(rVelPct - rPasso, rAlvo);         // desce sem passar do alvo
END_IF

rFreqHz  := rVelPct / 100.0 * rFreqMax;              // frequência de saída proporcional à velocidade

IF bFalha THEN                                       // estado 4: falha tem prioridade
    iEstado := 4;
ELSIF rVelPct < rAlvo THEN                           // estado 1: ainda abaixo do alvo
    iEstado := 1;
ELSIF rVelPct > rAlvo THEN                           // estado 3: ainda acima do alvo
    iEstado := 3;
ELSIF rVelPct > 0.0 THEN                             // estado 2: no alvo e girando
    iEstado := 2;
ELSE                                                 // estado 0: parado
    iEstado := 0;
END_IF
END_FUNCTION_BLOCK
