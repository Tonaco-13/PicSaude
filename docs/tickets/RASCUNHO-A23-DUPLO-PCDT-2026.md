# RASCUNHO A23 DUPLO — semáforo + posologia, do PCDT da Brucelose Humana 2025 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R3 (28/09 18:01 BRT), regra (b) — zoonose de relevância regional (PE), notificável, tratamento às vezes iniciado na APS |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** |
| **Fonte canônica** | **PCDT da Brucelose Humana — Portaria SECTICS/MS nº 22, de 12/05/2025**, corpus `pcdt-da-brucelose-humana.pdf` (216 págs. com anexos) |
| **Idade da fonte** | **2025 — FRESCA** |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

## §1 O elenco oficial — §9.4 Medicamentos (p. 16), com apresentações

- **cloridrato de doxiciclina** — comprimido 100 mg
- **rifampicina** — cápsula 300 mg; suspensão oral 20 mg/mL
- **sulfametoxazol + trimetoprima** — comp. 400+80 mg; susp. 40+8 mg/mL; sol. injetável 80+16 mg/mL
- **sulfato de estreptomicina** — pó p/ sol. injetável 1 g
- **sulfato de gentamicina** — sol. injetável 40 mg/mL

## §1a Esquemas e ressalvas citados

1. **Adultos (p. 14)**: a combinação **doxiciclina + aminoglicosídeo
   (estreptomicina OU gentamicina)** tem as menores taxas de insucesso;
   esquemas combinados superam monoterapia. Falha = persistência após
   6 semanas; recidiva = até 12 meses pós-fim (p. 14).
2. **Crianças (p. 15)**: >10 anos = esquema de adulto; **<10 anos =
   SMZ+TMP + rifampicina** (tetraciclinas restritas — dano dentário/ósseo);
   aminoglicosídeo+SMZ-TMP caso a caso.
3. **Gestantes (p. 16)**: quinolonas controversas (o PCDT discute, não
   prescreve); estreptomicina = risco de oto/nefrotoxicidade.
4. **Hidroxicloroquina** como adição ao esquema: evidência "incipiente"
   (p. 14) — **fora do elenco §9.4**.
5. **Ciprofloxacino**: citado entre classes estudadas (p. 14), **ausente do
   elenco §9.4** — o elenco da farmácia é o §9.4.

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 na lavratura — elenco INTEIRO presente**: doxiciclina
(p. 63/64/147) · rifampicina (p. 14/72/143) · sulfametoxazol (p. 77/144) ·
trimetoprima (p. 77/144) · estreptomicina (p. 77/158) · gentamicina
(p. 112/137). **Cinco substâncias 🟢-prontas** (SMZ+TMP como row composta,
o padrão `canon_ativo` da casa já une o par).

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) | Observação |
|---|---|---|
| doxiciclina + estreptomicina ou gentamicina | Esquema adulto — combinação de doxiciclina com aminoglicosídeo (estreptomicina OU gentamicina): menores taxas de insucesso (p. 14) | Falha avaliada às 6 semanas; recidiva até 12 meses (p. 14) |
| sulfametoxazol + trimetoprima + rifampicina | Esquema **<10 anos** (p. 15) | Tetraciclinas restritas na idade |
| rifampicina | Alternativa/combinadora nos esquemas; apresentação susp. p/ pediatria (p. 16) | — |

*Doses exatas em mg/dia e durações por esquema: tabela terapêutica do PCDT
(p. ~17-21) — extração complementar na assinatura se a caneta quiser as rows
de dose; os esquemas acima são os citáveis desta rodada.*

## §4 Pontos de decisão — a mesa do Fabiano

1. **A23 é chave única** (brucelose sem subchaves disputadas) — sem dilema P-6.
2. **Row composta SMZ+TMP**: o par entra como uma row (padrão `formoterol +
   budesonida` da casa) — confirmar grafia canon.
3. **Populações**: gestante e <10 anos têm esquemas distintos — o semáforo não
   tem metadado de população (a pendência A3 da caneta em lote); observações
   carregam.
4. **Colisões**: doxiciclina A23 × A51/A52/A53 (IST) — doses divergem; a chave
   `(ativo, CID)` resolve. Rifampicina é estreitamento de espectro novo no
   CSV — sem colisão conhecida.

---

**SELF-CHECK (R3, 28/09 ~18:0x BRT):** 3 citações conferidas contra o texto
extraído com marcadores de página: **3/3 ✅** — elenco §9.4 (p. 16) · esquema
adulto doxi+aminoglicosídeo (p. 14) · regra pediátrica <10a SMZ-TMP+rifampicina
(p. 15).
