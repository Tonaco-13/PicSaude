"""Custódia do laudo e do atestado ganha posse atual: encerrada_em + unicidade

`core`, decisão do Fabiano em 01/01/2027. Fecha os dois últimos objetos com
custódia que ainda não tinham a trava: receita (`c0e2f1a3b4d5`), exame
(`d4b8c1e07f36`), encaminhamento e contrarreferência (`a1c9e4d70b26`) já têm.

O QUE MUDA E POR QUÊ
--------------------
`laudo_custodia` e `atestado_custodia` nasceram como **ledger de
transferências** (`de`/`para`/`transferido_em`). Num ledger append-only não há
"linha ativa" para um índice único restringir, então a posse única, que é o R2
na camada de custódia (CLAUDE.md §2a), vivia só na convenção de código. É a
mesma situação do exame antes do J.10-CORE, e a solução é a mesma:

    posse atual  ⇔  encerrada_em IS NULL

ORDEM OBRIGATÓRIA DENTRO DO upgrade()
-------------------------------------
  1. COLUNA: `encerrada_em` nullable (toda linha histórica nasce "ativa").
  2. DATA-FIX: por objeto, mantém a mais recente por
     `(transferido_em DESC, id DESC)` e fecha as demais. Sem ele o índice
     estoura em qualquer banco com mais de uma linha por objeto.
  3. CONSTRAINT: índice único parcial, nos dois dialetos.
       laudo    PG 15+ : (laudo_id, item_id) NULLS NOT DISTINCT
                SQLite : (laudo_id, COALESCE(item_id, -1))
                Sem isso dois `(laudo, NULL)` não colidem, e NULL (laudo
                inteiro) é o único nível que o produto grava hoje.
       atestado os dois: (atestado_id)
                Objeto monolítico: a tabela não tem `item_id`.

DUAS DATAS, DE PROPÓSITO
------------------------
`encerrada_em` recebe o `transferido_em` da posse SEGUINTE: uma custódia
termina quando a próxima começa, e esse fato já estava gravado. O EVENTO leva a
hora da migração: inserir no ledger com data retroativa mudaria o conteúdo de
um período já fechado (R1, §2a).

Nos caminhos de hoje cada objeto grava UMA linha, então o esperado é o data-fix
não encontrar nada. Ele existe porque "não deveria acontecer" não é garantia.
"""
from __future__ import annotations

import json
from datetime import datetime

import sqlalchemy as sa
from alembic import op


# revision identifiers, used by Alembic.
revision = "c5f2a9d81e64"
down_revision = "598f8273be73"
branch_labels = None
depends_on = None


# O QUE ESTA MIGRAÇÃO AGIU SOBRE, congelado por valor (CLAUDE.md §9).
_IDX_LAUDO_PG = "uq_custodia_ativa_laudo_item_pg"
_IDX_LAUDO_SQLITE = "uq_custodia_ativa_laudo_item_sqlite"
_IDX_ATESTADO = "uq_custodia_ativa_atestado"

_ORIGEM = "migracao_posse_unica_laudo_atestado"


def _fechar_superadas(bind, tabela: str, coluna_obj: str, tem_item: bool) -> list[dict]:
    """Fecha as posses superadas e devolve o que fechou. Idempotente."""
    # Apelido no ORDER BY: um `-1` literal ali seria lido como nº de coluna.
    item_expr = "COALESCE(item_id, -1)" if tem_item else "-1"
    linhas = bind.execute(sa.text(
        f"""
        SELECT id, {coluna_obj}, {item_expr} AS nivel_item, de, para, transferido_em
          FROM {tabela}
         WHERE encerrada_em IS NULL
         ORDER BY {coluna_obj}, nivel_item, transferido_em DESC, id DESC
        """
    )).fetchall()

    fechadas: list[dict] = []
    grupo = mantida_id = inicio_da_seguinte = None
    for linha_id, obj_id, item, de, para, transferido_em in linhas:
        if (obj_id, item) != grupo:
            # Primeira do grupo = a mais recente: é a posse atual, fica aberta.
            grupo, mantida_id = (obj_id, item), linha_id
        else:
            bind.execute(
                sa.text(f"UPDATE {tabela} SET encerrada_em = :fim WHERE id = :id"),
                {"fim": inicio_da_seguinte, "id": linha_id},
            )
            fechadas.append({
                "obj_id": obj_id,
                "payload": json.dumps({
                    "custodia_id_encerrada": linha_id,
                    "custodia_id_mantida": mantida_id,
                    "de": de,
                    "para": para,
                    "encerrada_em": inicio_da_seguinte,
                    "nivel": "objeto" if item == -1 else "item",
                    "item_id": None if item == -1 else item,
                    "origem": _ORIGEM,
                }, ensure_ascii=False, default=str),
            })
        inicio_da_seguinte = transferido_em
    return fechadas


def _reconciliar(bind) -> int:
    """Data-fix dos dois objetos, com um evento no ledger por linha fechada.

    `instance_id` NULL: registro de migração, sem marca d'água de instalação.
    """
    agora = datetime.utcnow().isoformat()

    laudos = _fechar_superadas(bind, "laudo_custodia", "laudo_id", tem_item=True)
    for f in laudos:
        bind.execute(sa.text(
            """
            INSERT INTO laudo_eventos
                (laudo_id, tipo_evento, dados_json, criado_em, instance_id)
            VALUES
                (:obj_id, 'custodia_reconciliada_data_fix', :payload, :agora, NULL)
            """
        ), {**f, "agora": agora})

    atestados = _fechar_superadas(
        bind, "atestado_custodia", "atestado_id", tem_item=False)
    for f in atestados:
        bind.execute(sa.text(
            """
            INSERT INTO atestado_eventos
                (atestado_id, tipo_evento, ator_tipo, ator_id,
                 payload, created_at, instance_id)
            VALUES
                (:obj_id, 'custodia_reconciliada_data_fix', 'sistema', :origem,
                 :payload, :agora, NULL)
            """
        ), {**f, "agora": agora, "origem": _ORIGEM})

    return len(laudos) + len(atestados)


def upgrade() -> None:
    bind = op.get_bind()
    dialect = bind.dialect.name
    if dialect not in ("postgresql", "sqlite"):
        raise RuntimeError(
            f"Dialeto '{dialect}' não suportado (esperado postgresql ou sqlite)."
        )

    # 1. coluna
    op.add_column("laudo_custodia", sa.Column("encerrada_em", sa.DateTime(), nullable=True))
    op.add_column("atestado_custodia", sa.Column("encerrada_em", sa.DateTime(), nullable=True))

    # 2. data-fix, antes da constraint
    _reconciliar(bind)

    # 3. constraint
    if dialect == "postgresql":
        op.execute(
            f"CREATE UNIQUE INDEX {_IDX_LAUDO_PG} "
            "ON laudo_custodia (laudo_id, item_id) "
            "NULLS NOT DISTINCT "
            "WHERE encerrada_em IS NULL"
        )
    else:
        op.execute(
            f"CREATE UNIQUE INDEX {_IDX_LAUDO_SQLITE} "
            "ON laudo_custodia (laudo_id, COALESCE(item_id, -1)) "
            "WHERE encerrada_em IS NULL"
        )
    op.execute(
        f"CREATE UNIQUE INDEX {_IDX_ATESTADO} "
        "ON atestado_custodia (atestado_id) "
        "WHERE encerrada_em IS NULL"
    )


def downgrade() -> None:
    # Voltam o índice e a coluna. Os eventos do data-fix ficam: ledger não se apaga.
    op.execute(f"DROP INDEX IF EXISTS {_IDX_ATESTADO}")
    op.execute(f"DROP INDEX IF EXISTS {_IDX_LAUDO_PG}")
    op.execute(f"DROP INDEX IF EXISTS {_IDX_LAUDO_SQLITE}")
    op.drop_column("atestado_custodia", "encerrada_em")
    op.drop_column("laudo_custodia", "encerrada_em")
