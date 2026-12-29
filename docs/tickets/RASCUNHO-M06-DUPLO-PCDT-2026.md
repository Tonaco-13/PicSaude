# RASCUNHO M06 DUPLO — semáforo + posologia, do PCDT da Artrite Reumatoide 2026 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R2 (28/09 15:01 BRT), regra (b) — candidata sondada em rodadas anteriores; PCDT fresco e de alta carga APS |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** |
| **Fonte canônica** | **PCDT da Artrite Reumatoide — Portaria Conjunta SAES/SCTIE nº 33, de 19/01/2026** (180 págs.), corpus `pcdt-da-artrite-reumatoide.pdf`, índice `corpus-conitec-2026-08-30` |
| **Idade da fonte** | **2026 — FRESCA** (a mais nova da despensa com a do DM2) |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

---

## §1 O elenco oficial — §6.2.4 Fármacos (p. 13), por classe, com apresentações

**AINE (só estes dois — p. 10: "Os AINE incluídos neste Protocolo são o ibuprofeno e naproxeno")**
- ibuprofeno — comp. 200/300/600 mg; susp. oral 50 mg/mL
- naproxeno — comp. 250/500 mg

**Glicocorticoides**
- acetato de metilprednisolona (intra-articular) — pó p/ sol. inj. 40 mg/2 mL
- succinato sódico de metilprednisolona (IV) — pó p/ sol. inj. 40/125/500/1.000 mg
- prednisona — comp. 5/20 mg
- fosfato sódico de prednisolona — sol. oral 1/3 mg/mL

**MMCD sintéticos**
- metotrexato — comp. 2,5 mg; sol. inj. 25 mg/mL
- sulfassalazina — comp. 500 mg
- leflunomida — comp. 20 mg
- sulfato de hidroxicloroquina — comp. 400 mg
- difosfato de cloroquina — comp. 150 mg

**MMCD biológicos**
- adalimumabe 40 mg · certolizumabe pegol 200 mg · etanercepte 25/50 mg ·
  infliximabe 100 mg/10 mL · golimumabe 50 mg · abatacepte 125 mg/mL ·
  rituximabe 10 mg/mL · tocilizumabe 20 mg/mL (todos sol./pó injetável)

**MMCDsae / JAK**
- tofacitinibe 5 mg · baricitinibe 2/4 mg · upadacitinibe 15 mg (comp.)

**Imunossupressores**
- azatioprina 50 mg · ciclofosfamida 200/1.000 mg · ciclossporina 10–100 mg + sol. 100 mg/mL

## §1a Exclusões e ressalvas explícitas citadas

1. **Abatacepte pó 250 mg EXCLUÍDO** (Nota 1, p. 13 — descontinuação temporária de
   fabricação, petição Anvisa 15/03/2022).
2. **MMCDbio e MMCDsae NÃO preconizados na 1ª etapa** (p. 9 — só após ≥2
   esquemas de 1ª etapa, ≥3 meses cada, com atividade persistente por ICAD).
3. **Rituximabe reservado à 3ª etapa** (p. 10 — contraindicação absoluta,
   toxicidade ou falha aos MMCDbio/MMCDsae recomendados).
4. **Azatioprina/ciclosporina**: no elenco, mas o texto as marca como uso
   "histórico" com "significante incidência de eventos adversos" (p. 10) —
   entram com observação (§4.3).
5. AINE de uso crônico = sinal de doença não controlada, reavaliar (p. 10).

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 executado na lavratura**: TODAS as substâncias do
elenco constam (ibuprofeno p. 91/139 · naproxeno p. 92/206 · prednisona p. 56/143 ·
metilprednisolona p. 216 · prednisolona p. 55/57 · MTX p. 88/203 · SSZ p. 33/216 ·
LEF p. 88/201 · HCQ p. 106/216 · cloroquina p. 105/106 · adalimumabe p. 84/166 ·
certolizumabe p. 86/176 · etanercepte p. 87/189 · infliximabe p. 88/199 ·
golimumabe p. 88/194 · abatacepte p. 84/162 · rituximabe p. 89/210 ·
tocilizumabe p. 89/219 · tofacitinibe p. 89/219 · baricitinibe p. 85/171 ·
upadacitinibe p. 90/220 · azatioprina p. 85/171 · ciclofosfamida p. 86/176 ·
ciclosporina p. 86/177-179). **Elenco inteiro 🟢-pronto** pelo critério
refinado (protocolo 2026 E RENAME 2024). Única ausência: **ácido fólico** —
fora do §6.2.4, embora preconizado como co-adjuvante do MTX (§4.2).

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) | Observação |
|---|---|---|
| metotrexato | 1ª linha (monoterapia inicial); otimizar dose máxima tolerada por ≥3 meses antes de trocar (p. 9). **Ácido fólico 5 mg 1×/semana, 36 h após o MTX** (p. 9). | Quadro 5 (p. 20): hemograma/transaminases/creatinina 2-4 sem → 8-12 sem → 12 sem. |
| sulfassalazina · leflunomida · hidroxicloroquina | 1ª linha; HCQ preferida à cloroquina (perfil eficácia/segurança, p. 9); 2ª linha = troca simples ou combinação dupla (MTX/LEF + HCQ/SSZ) ou tripla (MTX+HCQ+SSZ) (p. 9). | Monitoramento Quadro 5 (p. 20). |
| ibuprofeno · naproxeno | Alívio sintomático em qualquer etapa — **menor dose pelo menor tempo possível** (p. 10). | Uso crônico = reavaliar tratamento de fundo (p. 10). |
| prednisona · metilprednisolona · prednisolona | Sintomático/pulsos conforme etapa; metilprednisolona IA para articulação única. | PCDT não fixa dose crônica de manutenção. |
| MMCDbio (8) · JAK (3) | 2ª etapa: 1 MMCDbio **associado ao MTX** (exceto contraindicação) ou 1 JAK (mono ou com MTX) (p. 9-10); 3ª etapa: outro bio/JAK não usado; rituximabe reservado (p. 10). | **Doses por substância moram no Material Suplementar** do PCDT — não extraídas nesta rodada; leitura complementar na assinatura (§4.4). |

## §4 Pontos de decisão — a mesa do Fabiano

1. **Chave M05 × M06** (família P-6): o PCDT cobre "artrite reumatoide" sem
   separar seropositiva (M05) de NE (M06). Proposta: flip de **M06** (o seletor
   oferece "artrite reumatoide" → M06.9 é o codificação de entrada comum);
   espelho M05 fica como decisão, não default.
2. **Ácido fólico**: fora do elenco §6.2.4 mas preconizado (p. 9). Row 🟢 com
   fonte na página 9, ou fora do semáforo (é co-adjuvante, não trata AR)?
3. **Imunossupressores (azatioprina/ciclofosfamida/ciclosporina)**: verdes com
   observação "uso histórico/reserva — perfil adverso (p. 10)" ou 🟡? A leitura
   literal do elenco diz verde; o texto pede a observação.
4. **Doses dos biológicos/JAK**: Material Suplementar — extrair antes da caneta
   ou flipar semáforo primeiro (posologia dessas rows fica para PR seguinte)?
5. **Colisões que a chave `(ativo, CID)` já resolve** (registro): metotrexato
   M06 × L20 (psoríase) × M45 (se EA canetar); naproxeno M06 × M16/M17 (dor
   crônica); ibuprofeno idem — a máquina do #269 discrimina; sem gesto extra.

---

**SELF-CHECK (R2, 28/09 ~15:0x BRT):** 4 citações conferidas contra o texto
extraído com marcadores de página do PDF do corpus: **4/4 ✅** — elenco §6.2.4
com apresentações (p. 13) · exclusão abatacepte-pó Nota 1 (p. 13) · ácido
fólico 5 mg/sem 36 h pós-MTX (p. 9) · AINE restritos ibuprofeno/naproxeno (p. 10).
