"""
routers/atestados.py
====================
Atestado médico como objeto sanitário MONOLÍTICO (sem itens).

ROTAS
-----
POST /atestados                       ← emissão digital
POST /atestados/fisica                ← emissão física (fire-and-forget)
GET  /atestados/{protocolo}           ← consulta autenticada (dono/admin)
GET  /atestados/{protocolo}/custodia  ← histórico de custódia

PDF e assinatura: ver get_pdf / pdf-assinado neste mesmo router (fatias 4-5).
Validação pública neutra: routers/publico.py.

Contrato de estados: domain/states_atestado.py. Ver docs/ARQUITETURA_ATESTADO.md.
"""
from __future__ import annotations

import hashlib
import json
import re
import uuid
from datetime import date, datetime, timedelta
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field, field_validator, model_validator

from app.auth.dependencies import require_role
from app.config import PICSAUDE_DEMO_MODE
from app.database_tx import get_tx
from app.domain.cid import (
    consultar_catalogo_cid,
    normalizar_codigo_cid,
    validar_codigo_cid_schema,
)
from app.domain.cofre_pfx import decifrar_pfx
from app.domain.conselho_profissional import IDS_CONSELHO_VALIDOS
from app.domain.ledger import registrar_evento_ledger
from app.domain.outbox import registrar_outbox
from app.domain.pdf_assinatura import (
    MetadataAssinatura,
    SenhaPfxInvalida,
    assinar_pdf_icp,
)
from app.domain.pdf_atestado import gerar_pdf_atestado
from app.domain.states_atestado import transicao_valida_atestado
from app.instance import get_instance_id_conn
from app.utils.helpers import (
    _assert_or_403,
    _normalizar_identidade_jwt,
    normalize_cns,
    normalize_cpf,
    normalize_nome,
)

router = APIRouter(prefix="/atestados", tags=["atestados"])

# ---------------------------------------------------------------------------
# Constantes de domínio
# ---------------------------------------------------------------------------

_CPF_NAO_IDENTIFICADO = "00000000000"      # convenção 6a — fluxo físico
_TIPOS_EMISSAO_VALIDOS = {"nova", "correcao"}

# "HH:MM" 24h — horário de comparecimento (sempre opcional, ver TICKET-ATESTADO-CONFORMIDADE).
_RE_HORA = re.compile(r"^([01]\d|2[0-3]):[0-5]\d$")


# ---------------------------------------------------------------------------
# Validadores compartilhados entre a emissão digital e a física
# ---------------------------------------------------------------------------

def _validar_conselho(v: Optional[str]) -> Optional[str]:
    """Aceita apenas conselhos do catálogo (`domain/conselho_profissional.py`).

    Não inventa default: NULL é 'não declarado', e o PDF trata isso como legado.
    """
    if v is None or not str(v).strip():
        return None
    conselho = str(v).strip().upper()
    if conselho not in IDS_CONSELHO_VALIDOS:
        raise ValueError(
            f"conselho inválido: {v!r}. Aceitos: {', '.join(sorted(IDS_CONSELHO_VALIDOS))}."
        )
    return conselho


def _validar_uf_registro(v: Optional[str]) -> Optional[str]:
    if v is None or not str(v).strip():
        return None
    uf = str(v).strip().upper()
    if len(uf) != 2 or not uf.isalpha():
        raise ValueError(f"uf_registro inválida: {v!r}. Use a sigla de 2 letras (ex.: 'PE').")
    return uf


def _validar_hora(v: Optional[str]) -> Optional[str]:
    if v is None or not str(v).strip():
        return None
    hora = str(v).strip()
    if not _RE_HORA.match(hora):
        raise ValueError(f"hora inválida: {v!r}. Use o formato 'HH:MM' (24h).")
    return hora


def _tem_horario(hora_inicio: Optional[str], hora_fim: Optional[str]) -> bool:
    """True se ao menos uma das horas de comparecimento foi declarada."""
    return bool((hora_inicio or "").strip() or (hora_fim or "").strip())


def _incoerencia_horas(hora_inicio: Optional[str], hora_fim: Optional[str]) -> Optional[str]:
    """Mensagem se as duas horas não formam um período válido; None se OK.

    Nasce de um atestado real (0bcd68c2) que saiu ASSINADO, com hash e
    ICP-Brasil, dizendo "das 12:00 às 12:00" — duração ZERO. O `_validar_hora`
    valida cada campo ISOLADAMENTE (só o formato HH:MM); faltava quem olhasse os
    dois juntos.

      - hora_fim sem hora_inicio → um fim sem começo não é período.
      - hora_fim não posterior a hora_inicio → duração zero/negativa (o caso
        12:00–12:00 que gerou o ticket).
      - hora_inicio sozinha é VÁLIDA — o documento a lê como "a partir das X".
      - ambas ausentes → OK (horário é OPCIONAL).

    Comparação por string: `_RE_HORA` garante HH:MM zero-padded, então a ordem
    lexicográfica é idêntica à temporal. Sem virada de meia-noite — decisão do
    Fabiano: atravessar o dia não é caso real, regra fica sem exceção.
    """
    ini = (hora_inicio or "").strip()
    fim = (hora_fim or "").strip()
    if not fim:
        return None
    if not ini:
        return (
            "hora_fim informada sem hora_inicio: informe a hora de início do "
            "comparecimento (ou remova a hora de término)."
        )
    if fim <= ini:
        return (
            f"hora_fim ({fim}) deve ser posterior a hora_inicio ({ini}): o "
            "período de comparecimento não pode ter duração zero ou negativa."
        )
    return None


def _incoerencia_afastamento_horario(
    dias_afastamento: Optional[int],
    hora_inicio: Optional[str],
    hora_fim: Optional[str],
) -> Optional[str]:
    """NAND afastamento×horário — mensagem se coexistem; None se OK.

    Um atestado ou AFASTA por dias, ou registra COMPARECIMENTO com horário — não
    os dois. É NAND ("não ambos"), NÃO XOR ("exatamente um"): ambos ausentes é
    válido — o comparecimento simples ("compareceu a atendimento nesta data",
    sem horário). Só a COEXISTÊNCIA de dias_afastamento > 0 com hora declarada é
    recusada.

    O `> 0` (e não `is not None`) é deliberado: `dias_afastamento = 0` equivale a
    "sem afastamento" (ver `_validade_de`), então não conflita com horário.
    """
    if (dias_afastamento or 0) > 0 and _tem_horario(hora_inicio, hora_fim):
        return (
            "afastamento e horário de comparecimento não coexistem no mesmo "
            "atestado: com dias_afastamento > 0, remova hora_inicio/hora_fim. Um "
            "atestado ou afasta por dias, ou registra comparecimento com hora."
        )
    return None


def _incoerencia_atestado(
    dias_afastamento: Optional[int],
    hora_inicio: Optional[str],
    hora_fim: Optional[str],
) -> Optional[str]:
    """Primeira incoerência encontrada entre horas e afastamento; None se OK.

    O NAND vem antes: quando há afastamento E horário, o híbrido é o defeito
    principal e a mensagem mais útil, mesmo que as horas fossem coerentes entre
    si. É a régua compartilhada pelo digital (que levanta) e pelo físico (que
    absorve).
    """
    return (
        _incoerencia_afastamento_horario(dias_afastamento, hora_inicio, hora_fim)
        or _incoerencia_horas(hora_inicio, hora_fim)
    )


# ---------------------------------------------------------------------------
# Schemas
# ---------------------------------------------------------------------------

class AtestadoIn(BaseModel):
    cns_prescritor:        str
    nome_prescritor:       Optional[str] = None
    cpf_paciente:          str
    nome_paciente:         str
    finalidade:            str                        # obrigatória
    municipio_emissao:     str                        # obrigatório — "local" do CFM
    indicacao_clinica:     Optional[str] = None       # opcional (privacidade)
    codigo_cid:            Optional[str] = None        # opcional
    dias_afastamento:      Optional[int] = None        # opcional
    data_documento:        Optional[str] = None        # ISO; default hoje
    hora_inicio:           Optional[str] = None        # "HH:MM" — comparecimento
    hora_fim:              Optional[str] = None        # "HH:MM" — comparecimento
    observacao_complementar: Optional[str] = None      # parágrafo extra; nunca substitui o corpo
    nome_profissional:     Optional[str] = None
    conselho:              Optional[str] = None        # CFM | CFO
    uf_registro:           Optional[str] = None        # UF do conselho regional
    registro_profissional: Optional[str] = None        # NÚMERO do registro
    assinatura_modo:       Optional[str] = None        # icp_brasil_local | gov_br_nuvem
    tipo_emissao:          str = "nova"
    origem_atestado_id:    Optional[int] = None

    _normalizar_conselho   = field_validator("conselho")(_validar_conselho)
    _normalizar_uf         = field_validator("uf_registro")(_validar_uf_registro)
    _normalizar_horas      = field_validator("hora_inicio", "hora_fim")(_validar_hora)
    # FORMATO é estrito (422); CATÁLOGO é suave e resolvido no endpoint.
    # Ver domain/cid.py para o porquê da assimetria.
    _normalizar_cid        = field_validator("codigo_cid")(validar_codigo_cid_schema)

    @field_validator("finalidade")
    @classmethod
    def _finalidade_nao_vazia(cls, v: str) -> str:
        if not (v or "").strip():
            raise ValueError("Finalidade é obrigatória.")
        return v.strip()

    @field_validator("municipio_emissao")
    @classmethod
    def _municipio_nao_vazio(cls, v: str) -> str:
        # O CFM exige "local e data" no atestado. A data sempre existiu; o local
        # passa a ser exigido AQUI (payload), não no schema — a coluna é nullable
        # porque os atestados já emitidos não podem ser reescritos (CLAUDE.md §1).
        if not (v or "").strip():
            raise ValueError(
                "Município de emissão é obrigatório (o CFM exige local e data no atestado)."
            )
        return v.strip()

    @field_validator("dias_afastamento")
    @classmethod
    def _dias_positivo(cls, v: Optional[int]) -> Optional[int]:
        if v is not None and v < 0:
            raise ValueError("dias_afastamento não pode ser negativo.")
        return v

    @model_validator(mode="after")
    def _coerencia(self):
        if self.tipo_emissao not in _TIPOS_EMISSAO_VALIDOS:
            raise ValueError(f"tipo_emissao inválido: {self.tipo_emissao!r}")
        if self.tipo_emissao != "nova" and self.origem_atestado_id is None:
            raise ValueError("origem_atestado_id é obrigatório para correção.")
        # Digital REJEITA a incoerência (422): há tela e usuário esperando a
        # resposta, então o erro é corrigível antes de emitir.
        msg = _incoerencia_atestado(self.dias_afastamento, self.hora_inicio, self.hora_fim)
        if msg:
            raise ValueError(msg)
        return self


class AtestadoFisicaIn(BaseModel):
    """Emissão exclusivamente física (fire-and-forget, CLAUDE.md §6).

    `municipio_emissao` é OPCIONAL aqui, ao contrário do digital. Motivo: o POST
    físico é disparado sem aguardar resposta — o papel já saiu na impressora
    quando o backend valida. Um 422 aqui não impediria a impressão; só perderia o
    registro central (o pior dos dois mundos). O local é exigido na TELA, onde
    ainda dá para corrigir antes de imprimir.
    """

    cns_prescritor:        str
    nome_prescritor:       Optional[str] = None
    nome_paciente:         Optional[str] = None       # físico pode não identificar
    finalidade:            str
    municipio_emissao:     Optional[str] = None
    indicacao_clinica:     Optional[str] = None
    codigo_cid:            Optional[str] = None
    dias_afastamento:      Optional[int] = None
    data_documento:        Optional[str] = None
    hora_inicio:           Optional[str] = None
    hora_fim:              Optional[str] = None
    observacao_complementar: Optional[str] = None
    nome_profissional:     Optional[str] = None
    conselho:              Optional[str] = None
    uf_registro:           Optional[str] = None
    registro_profissional: Optional[str] = None

    _normalizar_conselho = field_validator("conselho")(_validar_conselho)
    _normalizar_uf       = field_validator("uf_registro")(_validar_uf_registro)
    _normalizar_horas    = field_validator("hora_inicio", "hora_fim")(_validar_hora)

    @field_validator("codigo_cid")
    @classmethod
    def _cid_normalizado_sem_rejeitar(cls, v: Optional[str]) -> Optional[str]:
        """No FÍSICO o CID é normalizado mas NUNCA rejeitado — só no digital.

        Mesma razão já documentada acima para `municipio_emissao`: este POST é
        fire-and-forget (CLAUDE.md §6). O papel já saiu na impressora quando o
        backend valida. Um 422 aqui não desimprime nada — só descarta o registro
        central, que é o pior dos dois mundos: atestado no mundo, nada no ledger.

        Um CID malformado num atestado físico é um dado ruim; um atestado físico
        sem NENHUM registro é um buraco de auditoria. Preferimos o dado ruim,
        gravado e depois audível, ao silêncio.
        """
        return normalizar_codigo_cid(v)

    @field_validator("finalidade")
    @classmethod
    def _finalidade_nao_vazia(cls, v: str) -> str:
        if not (v or "").strip():
            raise ValueError("Finalidade é obrigatória.")
        return v.strip()

    @model_validator(mode="after")
    def _coerencia(self):
        # Físico ABSORVE, nunca 422 (martelo A) — mesma régua do CID logo acima
        # (`_cid_normalizado_sem_rejeitar`). Este POST é fire-and-forget: o papel
        # já saiu na impressora quando o backend valida. Um 422 aqui não desimprime
        # nada — só descartaria o registro central, trocando um dado ruim por um
        # buraco de auditoria.
        #
        # "Absorver" = registrar o atestado SEM o campo conflitante. O horário é o
        # que sobra: se for internamente incoerente (12:00–12:00, fim sem início)
        # OU conflitar com o afastamento (NAND), descartamos as duas horas e
        # gravamos o resto. Quando dias > 0, a forma coerente é "sem horário" — daí
        # sobrar o afastamento, não o horário.
        if _incoerencia_atestado(self.dias_afastamento, self.hora_inicio, self.hora_fim):
            self.hora_inicio = None
            self.hora_fim = None
        return self


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _localizar_ou_criar_prescritor(conn, cns: str, nome_hint: Optional[str], agora: str) -> int:
    row = conn.execute("SELECT id FROM prescritores WHERE cns = ?", (cns,)).fetchone()
    if row:
        return row["id"]
    nome = normalize_nome(nome_hint or "")
    if not nome:
        raise HTTPException(
            status_code=422,
            detail=(
                f"Prescritor com CNS '{cns}' não encontrado. "
                "Envie 'nome_prescritor' para registrá-lo automaticamente."
            ),
        )
    cursor = conn.execute(
        "INSERT INTO prescritores (cns, nome, ativo, created_at, updated_at) VALUES (?, ?, true, ?, ?)",
        (cns, nome, agora, agora),
    )
    return cursor.lastrowid


def _localizar_ou_criar_paciente(conn, cpf: str, nome: str, agora: str) -> int:
    row = conn.execute("SELECT id FROM pacientes WHERE cpf = ?", (cpf,)).fetchone()
    if row:
        return row["id"]
    cursor = conn.execute(
        "INSERT INTO pacientes (cpf, nome, ativo, created_at, updated_at) VALUES (?, ?, true, ?, ?)",
        (cpf, nome, agora, agora),
    )
    return cursor.lastrowid


def _calcular_hash_atestado(
    protocolo: str, cns: str, cpf: str, finalidade: str,
    indicacao: Optional[str], cid: Optional[str], dias: Optional[int],
    data_documento: str, municipio_emissao: Optional[str] = None,
    conselho: Optional[str] = None, uf_registro: Optional[str] = None,
    registro_profissional: Optional[str] = None,
    hora_inicio: Optional[str] = None, hora_fim: Optional[str] = None,
    observacao_complementar: Optional[str] = None,
) -> str:
    """Hash do documento canônico do atestado.

    `versao_esquema` sobe a cada campo MATERIAL que passa a ser impresso no
    documento — fora do hash, dois atestados com conteúdos diferentes teriam a
    mesma impressão digital:

      "2" — local de emissão, conselho/UF/registro e horário;
      "3" — observação complementar (texto livre que sai impresso no documento;
            diferente de `cid_consta_na_base`, que é metadado do nosso catálogo
            e fica fora do hash para não quebrar a reprodutibilidade — §2a R1).

    Atestados já emitidos guardam o hash que calcularam à época e nunca são
    recalculados (o hash é gravado uma vez na emissão), então o legado não muda.
    """
    doc = {
        "protocolo":             protocolo,
        "prescritor_cns":        cns,
        "paciente_cpf":          cpf,
        "finalidade":            finalidade,
        "indicacao_clinica":     indicacao,
        "codigo_cid":            cid,
        "dias_afastamento":      dias,
        "data_documento":        data_documento,
        "municipio_emissao":     municipio_emissao,
        "conselho":              conselho,
        "uf_registro":           uf_registro,
        "registro_profissional": registro_profissional,
        "hora_inicio":           hora_inicio,
        "hora_fim":              hora_fim,
        "observacao_complementar": observacao_complementar,
        "versao_esquema":        "3",
    }
    return hashlib.sha256(
        json.dumps(doc, ensure_ascii=False, sort_keys=True).encode()
    ).hexdigest()


def _validade_de(data_documento: str, dias: Optional[int]) -> Optional[str]:
    """Fim do período = data_documento + dias (só quando há afastamento)."""
    if not dias:
        return None
    try:
        base = date.fromisoformat(data_documento)
    except ValueError:
        return None
    return (base + timedelta(days=dias)).isoformat()


# ---------------------------------------------------------------------------
# Choke-point de posse do atestado — espelho do J.10-CORE (exame) e COER-2 (receita)
# ---------------------------------------------------------------------------

# Rótulo CANÔNICO por caminho (CLAUDE.md §3).
MOTIVOS_CUSTODIA_ATESTADO = frozenset({
    "emissao",   # POST /atestados: prescritor → paciente
})


def transferir_posse_atestado(
    conn, atestado_id: int,
    de: str, de_id: Optional[str],
    para: str, para_id: Optional[str],
    motivo: str, agora: str,
    *, instance_id: str,
) -> None:
    """Ponto ÚNICO de mudança de posse do atestado. Na mesma transação:
    fecha a posse ativa, abre a nova e emite `custodia_transferida`.

    Quem cede a posse é o ator do evento. Sem `item_id`: objeto monolítico.
    """
    if motivo not in MOTIVOS_CUSTODIA_ATESTADO:
        raise ValueError(
            f"motivo de custódia '{motivo}' não é canônico. "
            f"Conhecidos: {sorted(MOTIVOS_CUSTODIA_ATESTADO)}"
        )
    dados = {
        "de": de, "de_id": de_id,
        "para": para, "para_id": para_id,
        "motivo": motivo,
    }
    conn.execute(
        "UPDATE atestado_custodia SET encerrada_em = ? "
        "WHERE atestado_id = ? AND encerrada_em IS NULL",
        (agora, atestado_id),
    )
    conn.execute(
        """
        INSERT INTO atestado_custodia
          (atestado_id, de, para, transferido_em, encerrada_em, dados_json)
        VALUES (?, ?, ?, ?, NULL, ?)
        """,
        (atestado_id, de, para, agora, json.dumps(dados, ensure_ascii=False)),
    )
    registrar_evento_ledger(
        conn, objeto_tipo="atestado", objeto_id=atestado_id,
        tipo_evento="custodia_transferida", instance_id=instance_id,
        payload=dados, ator_tipo=de, ator_id=de_id,
    )


# ---------------------------------------------------------------------------
# POST /atestados — emissão digital
# ---------------------------------------------------------------------------

@router.post("", status_code=201)
def criar_atestado(
    payload: AtestadoIn,
    usuario=Depends(require_role("prescritor")),
):
    """Emite um atestado digitalmente. O atestado é entregue ao paciente:
    registra custódia prescritor → paciente na própria emissão."""
    papel, ident = _normalizar_identidade_jwt(usuario)

    cns = normalize_cns(payload.cns_prescritor)
    _assert_or_403(
        ident == cns,
        codigo="prescritor_mismatch",
        mensagem="CNS do payload não coincide com prescritor autenticado.",
    )
    cpf = normalize_cpf(payload.cpf_paciente)
    if cpf == _CPF_NAO_IDENTIFICADO:
        raise HTTPException(
            status_code=422,
            detail="Atestado digital exige CPF válido do paciente (use /atestados/fisica para não identificado).",
        )
    nome_pac = normalize_nome(payload.nome_paciente)
    protocolo = str(uuid.uuid4())
    agora = datetime.utcnow().isoformat()
    data_documento = payload.data_documento or date.today().isoformat()
    data_emissao = date.today().isoformat()
    data_validade = _validade_de(data_documento, payload.dias_afastamento)

    with get_tx() as conn:
        prescritor_id = _localizar_ou_criar_prescritor(conn, cns, payload.nome_prescritor, agora)

        if payload.origem_atestado_id is not None:
            origem = conn.execute(
                "SELECT pr.cns FROM atestados a "
                "JOIN prescritores pr ON pr.id = a.prescritor_id "
                "WHERE a.id = ?",
                (payload.origem_atestado_id,),
            ).fetchone()
            if not origem:
                raise HTTPException(
                    status_code=404,
                    detail=f"Atestado de origem id={payload.origem_atestado_id} não encontrado.",
                )
            _assert_or_403(
                origem["cns"] == ident,
                codigo="nao_e_dono_do_atestado",
                mensagem="O atestado de origem foi emitido por outro prescritor.",
            )

        paciente_id = _localizar_ou_criar_paciente(conn, cpf, nome_pac, agora)

        cursor = conn.execute(
            """
            INSERT INTO atestados
              (protocolo, prescritor_id, paciente_id, status, tipo_emissao,
               origem_atestado_id, finalidade, indicacao_clinica, codigo_cid,
               dias_afastamento, nome_profissional, registro_profissional,
               conselho, uf_registro, municipio_emissao, hora_inicio, hora_fim,
               observacao_complementar,
               assinatura_modo, data_documento, data_emissao, data_validade, criado_em)
            VALUES (?, ?, ?, 'emitido', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (protocolo, prescritor_id, paciente_id, payload.tipo_emissao,
             payload.origem_atestado_id, payload.finalidade, payload.indicacao_clinica,
             payload.codigo_cid, payload.dias_afastamento, payload.nome_profissional,
             payload.registro_profissional, payload.conselho, payload.uf_registro,
             payload.municipio_emissao, payload.hora_inicio, payload.hora_fim,
             payload.observacao_complementar,
             payload.assinatura_modo,
             data_documento, data_emissao, data_validade, agora),
        )
        atestado_id = cursor.lastrowid

        doc_hash = _calcular_hash_atestado(
            protocolo, cns, cpf, payload.finalidade, payload.indicacao_clinica,
            payload.codigo_cid, payload.dias_afastamento, data_documento,
            municipio_emissao=payload.municipio_emissao, conselho=payload.conselho,
            uf_registro=payload.uf_registro,
            registro_profissional=payload.registro_profissional,
            hora_inicio=payload.hora_inicio, hora_fim=payload.hora_fim,
            observacao_complementar=payload.observacao_complementar,
        )
        conn.execute(
            "UPDATE atestados SET assinatura_hash = ? WHERE id = ?",
            (doc_hash, atestado_id),
        )

        instance_id = get_instance_id_conn(conn)
        ev = {
            "tipo_emissao":       payload.tipo_emissao,
            "origem_atestado_id": payload.origem_atestado_id,
            "finalidade":         payload.finalidade,
            "tem_cid":            bool(payload.codigo_cid),
            "dias_afastamento":   payload.dias_afastamento,
        }
        registrar_evento_ledger(
            conn, objeto_tipo="atestado", objeto_id=atestado_id,
            tipo_evento="atestado_emitido", instance_id=instance_id,
            payload=ev, ator_tipo="prescritor", ator_id=cns,
        )
        registrar_outbox(conn, "atestado_emitido", "atestado", protocolo, ev,
                         instance_id=instance_id)

        # Custódia prescritor → paciente (o atestado é entregue ao paciente).
        transferir_posse_atestado(
            conn, atestado_id,
            "prescritor", cns, "paciente", cpf,
            "emissao", agora,
            instance_id=instance_id,
        )

    # CATÁLOGO — camada suave. Consultada DEPOIS da escrita, de propósito: o
    # resultado não pode influenciar se o atestado é gravado. Só informa a tela.
    #
    # Deliberadamente FORA do hash canônico e FORA do ledger. "Consta na nossa
    # base" é propriedade do NOSSO catálogo naquele instante, não do documento
    # clínico. No hash, quebraria a reprodutibilidade (CLAUDE.md §2a R1): o mesmo
    # atestado passaria a ter hash diferente só porque atualizamos o CSV.
    cid = consultar_catalogo_cid(payload.codigo_cid)

    return {
        "protocolo": protocolo,
        "status": "emitido",
        "tipo_emissao": payload.tipo_emissao,
        "finalidade": payload.finalidade,
        "codigo_cid": payload.codigo_cid,
        "cid_consta_na_base": cid.consta_na_base if cid else None,
        "cid_descricao": cid.descricao if cid else None,
        "dias_afastamento": payload.dias_afastamento,
        "data_documento": data_documento,
        "data_validade": data_validade,
        "assinatura_modo": payload.assinatura_modo,
        "assinatura_hash": doc_hash,
    }


# ---------------------------------------------------------------------------
# POST /atestados/fisica — emissão física (fire-and-forget)
# ---------------------------------------------------------------------------

@router.post("/fisica", status_code=201)
def criar_atestado_fisico(
    payload: AtestadoFisicaIn,
    usuario=Depends(require_role("prescritor")),
):
    """Emissão exclusivamente física: status terminal encerrada_localmente,
    CPF sentinela, sem cadeia de custódia (convenções 6 e 6a)."""
    papel, ident = _normalizar_identidade_jwt(usuario)
    cns = normalize_cns(payload.cns_prescritor)
    _assert_or_403(
        ident == cns, codigo="prescritor_mismatch",
        mensagem="CNS do payload não coincide com prescritor autenticado.",
    )
    cpf = _CPF_NAO_IDENTIFICADO
    nome_pac = normalize_nome(payload.nome_paciente or "Não identificado")
    protocolo = str(uuid.uuid4())
    agora = datetime.utcnow().isoformat()
    data_documento = payload.data_documento or date.today().isoformat()
    data_emissao = date.today().isoformat()

    with get_tx() as conn:
        prescritor_id = _localizar_ou_criar_prescritor(conn, cns, payload.nome_prescritor, agora)
        paciente_id = _localizar_ou_criar_paciente(conn, cpf, nome_pac, agora)

        cursor = conn.execute(
            """
            INSERT INTO atestados
              (protocolo, prescritor_id, paciente_id, status, tipo_emissao,
               finalidade, indicacao_clinica, codigo_cid, dias_afastamento,
               nome_profissional, registro_profissional,
               conselho, uf_registro, municipio_emissao, hora_inicio, hora_fim,
               observacao_complementar,
               data_documento, data_emissao, criado_em)
            VALUES (?, ?, ?, 'encerrada_localmente', 'fisica', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (protocolo, prescritor_id, paciente_id, payload.finalidade,
             payload.indicacao_clinica, payload.codigo_cid, payload.dias_afastamento,
             payload.nome_profissional, payload.registro_profissional,
             payload.conselho, payload.uf_registro, payload.municipio_emissao,
             payload.hora_inicio, payload.hora_fim,
             payload.observacao_complementar,
             data_documento, data_emissao, agora),
        )
        atestado_id = cursor.lastrowid
        instance_id = get_instance_id_conn(conn)

        for tipo in ("atestado_impresso", "encerrada_localmente"):
            registrar_evento_ledger(
                conn, objeto_tipo="atestado", objeto_id=atestado_id,
                tipo_evento=tipo, instance_id=instance_id,
                payload={"finalidade": payload.finalidade, "motivo": "emissao_fisica"},
                ator_tipo="prescritor", ator_id=cns,
            )

    return {"protocolo": protocolo, "status": "encerrada_localmente", "tipo_emissao": "fisica"}


# ---------------------------------------------------------------------------
# Helpers de leitura
# ---------------------------------------------------------------------------

def _carregar_atestado(conn, protocolo: str) -> dict:
    row = conn.execute(
        """
        SELECT a.*, pr.cns AS cns_prescritor, pr.nome AS nome_prescritor,
               pa.cpf AS cpf_paciente, pa.nome AS nome_paciente
          FROM atestados a
          JOIN prescritores pr ON pr.id = a.prescritor_id
          JOIN pacientes    pa ON pa.id = a.paciente_id
         WHERE a.protocolo = ?
        """,
        (protocolo,),
    ).fetchone()
    if not row:
        raise HTTPException(status_code=404, detail=f"Atestado '{protocolo}' não encontrado.")
    return dict(row)


def _exigir_leitura(dados: dict, usuario: dict) -> None:
    """Autoriza leitura do atestado: admin, prescritor-autor ou paciente-titular.

    O paciente sentinela (fluxo físico não identificado, CPF 00000000000) nunca
    é titular — atestado físico não entra em custódia digital nem é lido pelo
    paciente. (Revisão #60 — o detentor da custódia precisa de acesso autenticado.)
    """
    role = usuario["role"]
    if role == "prescritor":
        _assert_or_403(
            normalize_cns(usuario["sub"]) == dados["cns_prescritor"],
            codigo="nao_e_dono_do_atestado",
            mensagem="Este atestado foi emitido por outro prescritor.",
        )
    elif role == "paciente":
        cpf = normalize_cpf(usuario["sub"])
        _assert_or_403(
            cpf != _CPF_NAO_IDENTIFICADO and cpf == dados["cpf_paciente"],
            codigo="nao_e_titular_do_atestado",
            mensagem="Este atestado pertence a outro paciente.",
        )
    # admin: leitura irrestrita


# ---------------------------------------------------------------------------
# GET /atestados/{protocolo} — consulta autenticada
# ---------------------------------------------------------------------------

@router.get("/{protocolo}")
def get_atestado(
    protocolo: str,
    usuario=Depends(require_role("prescritor", "admin", "paciente")),
):
    with get_tx() as conn:
        dados = _carregar_atestado(conn, protocolo)
    _exigir_leitura(dados, usuario)
    return {
        "protocolo": dados["protocolo"],
        "status": dados["status"],
        "tipo_emissao": dados["tipo_emissao"],
        "finalidade": dados["finalidade"],
        "indicacao_clinica": dados["indicacao_clinica"],
        "codigo_cid": dados["codigo_cid"],
        "dias_afastamento": dados["dias_afastamento"],
        "data_documento": dados["data_documento"],
        "data_emissao": dados["data_emissao"],
        "data_validade": dados["data_validade"],
        "municipio_emissao": dados["municipio_emissao"],
        "hora_inicio": dados["hora_inicio"],
        "hora_fim": dados["hora_fim"],
        "observacao_complementar": dados["observacao_complementar"],
        "conselho": dados["conselho"],
        "uf_registro": dados["uf_registro"],
        "registro_profissional": dados["registro_profissional"],
        "assinatura_modo": dados["assinatura_modo"],
        "assinatura_hash": dados["assinatura_hash"],
        "nome_paciente": dados["nome_paciente"],
        "nome_prescritor": dados["nome_prescritor"],
    }


# ---------------------------------------------------------------------------
# GET /atestados/{protocolo}/custodia — histórico de custódia
# ---------------------------------------------------------------------------

@router.get("/{protocolo}/custodia")
def get_custodia_atestado(
    protocolo: str,
    usuario=Depends(require_role("prescritor", "admin", "paciente")),
):
    with get_tx() as conn:
        dados = _carregar_atestado(conn, protocolo)
        _exigir_leitura(dados, usuario)
        rows = conn.execute(
            """
            SELECT de, para, transferido_em, dados_json
              FROM atestado_custodia WHERE atestado_id = ? ORDER BY id
            """,
            (dados["id"],),
        ).fetchall()
    return {
        "protocolo": protocolo,
        "custodia": [
            {
                "de": r["de"], "para": r["para"],
                "transferido_em": str(r["transferido_em"]),
                "contexto": json.loads(r["dados_json"]) if r["dados_json"] else None,
            }
            for r in rows
        ],
    }


# ---------------------------------------------------------------------------
# PDF institucional + assinatura ICP-Brasil (PAdES)
# ---------------------------------------------------------------------------

def _pdf_de_dados(dados: dict) -> bytes:
    return gerar_pdf_atestado(
        protocolo=dados["protocolo"], status=dados["status"],
        tipo_emissao=dados["tipo_emissao"], finalidade=dados["finalidade"],
        indicacao_clinica=dados["indicacao_clinica"], codigo_cid=dados["codigo_cid"],
        dias_afastamento=dados["dias_afastamento"], data_documento=dados["data_documento"],
        data_validade=dados["data_validade"], assinatura_modo=dados["assinatura_modo"],
        assinatura_hash=dados["assinatura_hash"], nome_prescritor=dados["nome_prescritor"],
        cns_prescritor=dados["cns_prescritor"], registro_profissional=dados["registro_profissional"],
        nome_paciente=dados["nome_paciente"], cpf_paciente=dados["cpf_paciente"],
        conselho=dados["conselho"], uf_registro=dados["uf_registro"],
        municipio_emissao=dados["municipio_emissao"],
        hora_inicio=dados["hora_inicio"], hora_fim=dados["hora_fim"],
        observacao_complementar=dados["observacao_complementar"],
        is_demo=PICSAUDE_DEMO_MODE,
    )


def _carregar_certificado_ativo(conn, prescritor_id: int):
    row = conn.execute(
        """
        SELECT pfx_cifrado, pfx_iv, pfx_tag, hash_cert_der, serial,
               nome_no_certificado, cpf_no_certificado
          FROM prescritor_certificados
         WHERE prescritor_id = ? AND ativo = TRUE
        """,
        (prescritor_id,),
    ).fetchone()
    return dict(row) if row else None


@router.get("/{protocolo}/pdf")
def get_pdf_atestado(
    protocolo: str,
    usuario=Depends(require_role("prescritor", "admin", "paciente")),
):
    with get_tx() as conn:
        dados = _carregar_atestado(conn, protocolo)
    _exigir_leitura(dados, usuario)
    pdf = _pdf_de_dados(dados)
    return StreamingResponse(
        iter([pdf]), media_type="application/pdf",
        headers={"Content-Disposition": f"inline; filename=atestado_{protocolo[:8]}.pdf"},
    )


class PdfAssinadoRequest(BaseModel):
    senha_pfx: str = Field(..., min_length=1, max_length=200)


@router.post("/{protocolo}/pdf-assinado", response_class=StreamingResponse)
def get_pdf_assinado_atestado(
    protocolo: str,
    body: PdfAssinadoRequest,
    usuario=Depends(require_role("prescritor")),
):
    """Gera o PDF do atestado e embute assinatura ICP-Brasil (PAdES-B) com o
    certificado do prescritor no cofre. Transiciona emitido → assinado.
    Bloqueado em DEMO_MODE; senha usada uma vez, não persistida."""
    if PICSAUDE_DEMO_MODE:
        raise HTTPException(
            status_code=403,
            detail={"codigo": "demo_mode_ativo",
                    "mensagem": "Assinatura com certificado desabilitada em modo demo."},
        )
    cns_token = normalize_cns(usuario.get("sub") or "")
    with get_tx() as conn:
        dados = _carregar_atestado(conn, protocolo)
        _assert_or_403(
            cns_token == dados["cns_prescritor"],
            codigo="nao_e_dono_do_atestado",
            mensagem="Somente o prescritor que emitiu o atestado pode assiná-lo.",
        )
        if (dados["assinatura_modo"] or "") != "icp_brasil_local":
            raise HTTPException(
                status_code=422,
                detail="Atestado não usa assinatura ICP-Brasil local (assinatura_modo != 'icp_brasil_local').",
            )
        cert = _carregar_certificado_ativo(conn, dados["prescritor_id"])
        if not cert:
            raise HTTPException(
                status_code=422,
                detail="Nenhum certificado ICP-Brasil ativo. Faça upload via POST /prescritor/certificado.",
            )

        pfx_bytes = decifrar_pfx(
            bytes(cert["pfx_cifrado"]), bytes(cert["pfx_iv"]), bytes(cert["pfx_tag"]),
        )
        meta = MetadataAssinatura(
            nome_prescritor=cert["nome_no_certificado"] or dados["nome_prescritor"] or "",
            cpf_prescritor=cert["cpf_no_certificado"],
            razao="Atestado médico digital PicSaúde",
        )
        try:
            pdf_assinado = assinar_pdf_icp(
                pdf_bytes=_pdf_de_dados(dados), pfx_bytes=pfx_bytes,
                senha=body.senha_pfx, metadata=meta,
            )
        except SenhaPfxInvalida:
            raise HTTPException(status_code=401, detail="Senha do certificado inválida.")
        finally:
            del pfx_bytes

        # Transição emitido → assinado (idempotente: se já assinado, só registra).
        if transicao_valida_atestado(dados["status"], "assinado"):
            conn.execute("UPDATE atestados SET status = 'assinado' WHERE id = ?", (dados["id"],))

        import hashlib as _hashlib
        instance_id = get_instance_id_conn(conn)
        registrar_evento_ledger(
            conn, objeto_tipo="atestado", objeto_id=dados["id"],
            tipo_evento="atestado_assinado", instance_id=instance_id,
            payload={"hash_pdf": _hashlib.sha256(pdf_assinado).hexdigest(),
                     "serial_cert": cert["serial"], "hash_cert_der": cert["hash_cert_der"],
                     "nivel_pades": "B"},
            ator_tipo="prescritor", ator_id=cns_token,
        )

    return StreamingResponse(
        iter([pdf_assinado]), media_type="application/pdf",
        headers={"Content-Disposition": f'inline; filename="atestado-{protocolo[:8]}-assinado.pdf"'},
    )
