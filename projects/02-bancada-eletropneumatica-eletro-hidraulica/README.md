[← Todos os projetos](../../README.md)

# Bancada pneumática e hidráulica: controle sequencial em Ladder

## 1. Visão geral

<div align="justify">

Dois cilindros avançam e recuam em uma ordem fixa, com ar comprimido ou com óleo. O CLP comanda a sequência, confere cada movimento pelos sensores e para quando algo falha.

Um único programa atende aos dois circuitos. **Todo o controle foi desenvolvido em Ladder (LD).** Só a simulação dos cilindros usa Structured Text (ST).

O projeto original, de 2014, colocou um CLP Siemens S7-1200 em uma bancada didática do SENAI CIMATEC. Esta versão, a **V2**, refaz a bancada em simulação e acrescenta diagnóstico, emergência e telas novas. A troca para o Altus XP340 veio só da limitação de uso do S7-1200. [Veja a comparação](documentacao.pdf).

</div>

![Tela de processo durante um ciclo](telas/processo-em-ciclo.png)

<a name="programa-do-clp"></a>

## 2. Programação Ladder

| Bloco | Função |
|---|---|
| `FB_Sequencia` | Executa os quatro passos do ciclo |
| `PRG_Modos` | Trata modos, alarmes e emergência |
| `PRG_Saidas` | Confere se o movimento é permitido e liga os solenoides |
| `PRG_LeEntradas` e `PRG_EscreveSaidas` | Ligam o programa às 9 entradas e 7 saídas digitais |
| `PRG_IHM` | Cuida dos comandos e das mensagens das telas |

```mermaid
flowchart LR
  ENT["Entradas<br/>sensores e botões"] --> MODOS["PRG_Modos<br/>modos e alarmes"]
  IHM["IHM<br/>PRG_IHM"] <--> MODOS
  MODOS --> SEQ["FB_Sequencia<br/>sequência"]
  SEQ --> SAI["PRG_Saidas<br/>intertravamentos"]
  SAI --> Q["Saídas<br/>solenoides"]
```

<div align="justify">

Esta rede avança o cilindro A. Com o sistema ligado, quem pede o movimento é a sequência, em automático, ou o operador, em manual.

</div>

![Rede em Ladder que avança o cilindro A](controle/rede-movimento-a-mais.svg)

**[Ver o programa completo em Ladder (PDF)](controle/ladder.pdf)**

## 3. Tecnologias e funcionamento

<div align="justify">

- **CLP:** Altus Nexto Xpress XP340, em simulação
- **Software:** MasterTool IEC XE 3.78
- **IHM:** WebVisu, com login de operador e administrador
- **Banco de dados:** SQLite, com o histórico de alarmes gravado pelo CLP
- **Emergência:** relé de segurança que corta a energia das válvulas, projetado com base na NR-12

O operador escolhe o circuito, liga o sistema e aciona o Start:

- **Pneumática:** B avança, A recua, B recua e A avança.
- **Hidráulica:** A avança, B recua, A recua e B avança.

O ciclo pode ser único, contínuo, passo a passo ou manual.

</div>

<a name="ihm"></a>

## 4. Demonstração e testes

![Ciclo hidráulico completo na tela de processo](telas/ciclo-hidraulico.gif)

| Login | Comando manual | Histórico de alarmes |
|---|---|---|
| [![Tela de login](telas/login.png)](telas/login.png) | [![Tela de comando manual](telas/manual.png)](telas/manual.png) | [![Histórico de alarmes](telas/historico.png)](telas/historico.png) |

<a name="controle-e-proteções"></a>

<div align="justify">

Os [testes](documentacao.pdf) cobriram os dois circuitos, os modos de operação, a emergência e falhas de cilindros, sensores e fiação.

Tudo foi feito em simulação, sem CLP físico. Em uma máquina, a parte de segurança precisa ser validada conforme a NR-12. Veja as [limitações e melhorias futuras](documentacao.pdf).

</div>

<a name="entradas-e-saídas"></a>

## 5. Documentação

<div align="justify">

- **Programa:** [Ladder em PDF](controle/ladder.pdf), [controle](controle/controle.xml) e [simulação](simulacao/simulacao.xml) para o MasterTool, [modelo dos cilindros em Structured Text](simulacao/FB_Planta.st) e [telas](telas/importar)
- **Banco de dados:** [histórico de alarmes em SQLite](banco-de-dados/historico-de-alarmes.sqlite), [consulta para ler](banco-de-dados/consulta.sql) e [relatório de falhas](banco-de-dados/relatorio-de-falhas.sql)
- **Projeto:** [documentação técnica em PDF](documentacao.pdf), com circuitos (p. 3), entradas, saídas, ligação e sensores PNP e NPN (p. 5), blocos do programa (p. 8), falhas e proteções (p. 10), telas (p. 12), testes (p. 14), roteiro de comissionamento (p. 16) e melhorias (p. 16)
- **Como abrir:** o [passo a passo](documentacao.pdf) está na página 17

O projeto original foi feito em grupo. A V2 foi desenvolvida individualmente, com apoio de IA (Claude, da Anthropic) em código, testes e documentação.

</div>
