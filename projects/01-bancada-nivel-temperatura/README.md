[← Todos os projetos](../../README.md)

# Controle de nível e temperatura: CLP em Ladder e supervisório

## 1. Visão geral

<div align="justify">

A água desce de um tanque para o outro, é aquecida e volta por uma bomba. O CLP controla esse ciclo sozinho, e o operador acompanha e comanda pelo supervisório **Elipse E3**, ligado por **Modbus TCP**.

O objetivo é manter o processo funcionando sem o operador e desligar o que for preciso quando algo falha. **Os alarmes, os intertravamentos e o comando das saídas foram desenvolvidos em Ladder (LD).**

O projeto original, meu TCC, integrou uma bancada física do SENAI CIMATEC com CLP Altus XP340, inversor Optidrive E3 e Elipse E3. Esta versão, a **V2**, refaz a bancada em simulação, com programa novo, comando manual, diagnóstico de sensores e supervisório refeito. [Veja a comparação](documentacao.pdf).

</div>

![Supervisório em modo automático](telas/automatico.png)

<a name="programa-do-clp"></a>

## 2. Programação Ladder

<div align="justify">

O programa tem quatro partes. Nenhuma saída liga sem passar pelo Ladder.

- **`PLC_PRG`, em Ladder:** liga e desliga o sistema, trata alarmes e intertravamentos e comanda a válvula, o aquecedor e a bomba.
- **`PRG_Sequenciador`, em Structured Text:** executa o ciclo automático, etapa por etapa.
- **`MB_Interface`, em Structured Text:** troca comandos e estados com o supervisório.
- **`PRG_Plant`, em Structured Text:** simula os tanques, os sensores e as falhas.

</div>

```mermaid
flowchart LR
  E3["Elipse E3<br/>supervisório"] <-->|"Modbus TCP"| MB["MB_Interface<br/>comunicação"]
  MB <--> LD["PLC_PRG<br/>Ladder"]
  SEQ["PRG_Sequenciador<br/>ciclo automático"] --> LD
  LD <--> PLANTA["PRG_Plant<br/>simulação"]
```

<div align="justify">

A rede abaixo comanda a bomba. Em automático, ela obedece ao ciclo. Em manual, obedece ao operador. Nos dois casos, a bomba só liga se houver água no T2, se o T1 não estiver cheio e se não houver falha.

</div>

![Rede em Ladder que comanda a bomba](controle/rede-bomba.svg)

**[Ver o programa completo em Ladder (PDF)](controle/ladder.pdf)**

<a name="modbus-tcp"></a>
<a name="entradas-e-saídas"></a>

## 3. Tecnologias e funcionamento

<div align="justify">

- **CLP:** CODESYS V3.5 SP22, em um CLP virtual, com linguagens da IEC 61131-3
- **Supervisório:** Elipse E3 6.9, com processo, tendências, alarmes e login
- **Comunicação:** Modbus TCP, com [20 tags](documentacao.pdf) e proposta de rede para a bancada
- **Sinais:** 3 entradas digitais, 2 entradas analógicas de 4 a 20 mA e 3 saídas digitais

O ciclo tem três fases:

1. **Aquecimento:** a válvula enche o tanque de baixo, e o aquecedor leva a água à temperatura desejada.
2. **Recirculação:** a bomba devolve a água ao tanque de cima, e a válvula a traz de volta, cinco vezes.
3. **Equilíbrio:** os dois tanques ficam em 50 % por 60 segundos, e o ciclo recomeça.

</div>

<a name="supervisório"></a>

## 4. Demonstração e testes

<div align="justify">

Veja o sistema funcionando:

- [Ciclo automático](https://cdn.jsdelivr.net/gh/rafaelfrotam-ai/automation-engineering-portfolio@main/projects/01-bancada-nivel-temperatura/videos/ciclo-automatico.mp4) (vídeo)
- [Falhas e alarmes](https://cdn.jsdelivr.net/gh/rafaelfrotam-ai/automation-engineering-portfolio@main/projects/01-bancada-nivel-temperatura/videos/falhas-e-alarmes.mp4) (vídeo)
- [Comando manual](https://cdn.jsdelivr.net/gh/rafaelfrotam-ai/automation-engineering-portfolio@main/projects/01-bancada-nivel-temperatura/videos/modo-manual.mp4) (vídeo)

Os vídeos mostram uma versão anterior, sem os avisos de falta de água no ciclo e de temperatura parada.

</div>

| Comando manual | Tendências |
|---|---|
| [![Tela de comando manual](telas/manual.png)](telas/manual.png) | [![Tela de tendências](telas/tendencias.png)](telas/tendencias.png) |

<a name="controle-e-proteções"></a>

<div align="justify">

Os [testes](documentacao.pdf) cobriram o ciclo completo, o comando manual, a comunicação e as principais falhas:

- **Fio do sensor rompido:** o sistema desliga em meio segundo e mostra qual sensor falhou.
- **Água quente demais:** o sistema desliga e só volta depois que a água esfria e o operador reconhece o alarme.
- **Falta de água no tanque de baixo:** o ciclo pausa, e o alarme fica na tela até o operador reconhecer.
- **Temperatura que não muda com o aquecedor ligado:** depois de 60 segundos, o aquecedor desliga e o operador é avisado.
- **Etapa demorando demais:** o ciclo pausa e avisa o operador.

Tudo foi testado em simulação, sem CLP físico, e as proteções não são uma função de segurança certificada. A documentação traz as [limitações e as melhorias futuras](documentacao.pdf).

</div>

## 5. Documentação

<div align="justify">

- **Programa:** [Ladder em PDF](controle/ladder.pdf), [arquivo para o CODESYS](controle/programa-codesys.xml) e código em Structured Text do [ciclo automático](controle/PRG_Sequenciador.st), da [comunicação](controle/MB_Interface.st), dos [tanques](simulacao/PRG_Plant.st) e do [inversor](simulacao/FB_Optidrive_Sim.st)
- **Projeto:** [documentação técnica em PDF](documentacao.pdf), com P&ID (p. 3), entradas, saídas e ligação (p. 4), ciclo automático (p. 6), matriz de causa e efeito (p. 8), rede e Modbus (p. 9), supervisório (p. 12), testes (p. 13), solução de problemas (p. 15), roteiro de comissionamento (p. 16) e melhorias (p. 17)
- **Como abrir:** importe o arquivo do programa no CODESYS e deixe a `MainTask` em 20 ms, com `PRG_Plant`, `PRG_Sequenciador`, `PLC_PRG` e `MB_Interface`, nesta ordem. O servidor Modbus é criado à parte, como mostra a documentação (p. 9). O projeto do Elipse E3 não está no repositório.

O projeto original foi feito em dupla. A V2 foi desenvolvida individualmente, com apoio de IA (Claude, da Anthropic) em código, testes e documentação.

</div>
