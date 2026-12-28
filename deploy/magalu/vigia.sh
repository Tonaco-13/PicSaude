#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# vigia.sh: checagem LOCAL a cada 5 minutos (timer picsaude-vigia).
#
#   · site pela borda (Caddy → web → banco): /health/db;
#   · disco abaixo de 90%;
#   · memória: o servidor com pelo menos 10% livre; cada contêiner abaixo de
#     90% do próprio limite (o do compose); e nenhum contêiner morto por falta
#     de memória (evento OOM) desde a última rodada;
#   · .env editado e não aplicado (ver aplicar-env.sh);
#   · nenhuma porta escutando para fora além de 22, 80 e 443. Uma porta
#     publicada pelo Docker passaria por fora do ufw, e aqui ela aparece.
#
# Avisa ao CAIR e ao VOLTAR (não repete a cada 5 minutos). Quando está tudo
# bem, pinga o vigia externo (PICSAUDE_PING_VIGIA_URL). Se o servidor inteiro
# cair, os pings param e é o serviço externo que avisa.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=vigia
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env

# Publicação, reset ou backup em andamento: o site pode estar fora de
# propósito. Pula esta rodada sem pingar; o vigia externo tem folga.
exec 9>"$PICSAUDE_ESTADO/.trava"
if ! flock -n 9; then
  log "operação em andamento; pulando esta rodada"
  exit 0
fi

problemas=()

# Endereços a conferir: os do .env APLICADO (estado/env.ok). Um .env editado e
# ainda não aplicado é um problema em si, mas não pode virar "site fora".
lista_enderecos="${PICSAUDE_SITE_ADDRESS:-localhost}"
if [ -f "$PICSAUDE_ENV_OK" ]; then
  lista_enderecos="$(var_de_arquivo "$PICSAUDE_ENV_OK" PICSAUDE_SITE_ADDRESS)"
  env_aplicado || problemas+=(".env editado e não aplicado (aplicar-env.sh ou aplicar-env.sh --desfazer)")
fi

while IFS= read -r endereco; do
  if ! saude_borda "$endereco"; then
    sleep 20
    saude_borda "$endereco" || problemas+=("site fora em $endereco: /health/db não respondeu 200 pela borda")
  fi
done < <(enderecos "$lista_enderecos")

uso_disco="$(df --output=pcent / | tail -1 | tr -dc '0-9')"
[ "${uso_disco:-0}" -lt 90 ] || problemas+=("disco em ${uso_disco}%")

# ── Memória ─────────────────────────────────────────────────────────────────
mem_total="$(awk '/^MemTotal:/{print $2}' /proc/meminfo)"
mem_disp="$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)"
mem_livre_pct=$(( mem_disp * 100 / mem_total ))
[ "$mem_livre_pct" -ge "${PICSAUDE_VIGIA_MEM_LIVRE_MIN:-10}" ] \
  || problemas+=("memória do servidor quase no fim: ${mem_livre_pct}% livre")

ids="$(docker ps -q --filter label=com.docker.compose.project=picsaude 2>/dev/null || true)"
if [ -n "$ids" ]; then
  # shellcheck disable=SC2086
  while read -r nome pct; do
    pct="${pct%\%}"
    [ "${pct%%.*}" -lt "${PICSAUDE_VIGIA_MEM_CONTEINER_MAX:-90}" ] 2>/dev/null \
      || problemas+=("$nome usando ${pct}% do limite de memória")
  done < <(docker stats --no-stream --format '{{.Name}} {{.MemPerc}}' $ids 2>/dev/null || true)
fi

# Contêiner morto por falta de memória entre uma rodada e outra (o restart
# automático o traz de volta e a checagem de site não veria nada).
desde="$(cat "$PICSAUDE_ESTADO/vigia.desde" 2>/dev/null || date -d '-6 min' +%s)"
agora="$(date +%s)"
ooms="$(docker events --since "$desde" --until "$agora" \
          --filter type=container --filter event=oom \
          --filter label=com.docker.compose.project=picsaude \
          --format '{{.Actor.Attributes.name}}' 2>/dev/null \
        | sort | uniq -c | awk '{printf "%s (%sx) ", $2, $1}' || true)"
echo "$agora" > "$PICSAUDE_ESTADO/vigia.desde"
[ -z "$ooms" ] || problemas+=("contêiner morto por falta de memória (OOM): ${ooms% }")

# Portas TCP/UDP escutando em endereços NÃO-loopback, fora da lista esperada.
# 68 e 546 = cliente DHCP (v4/v6) da própria máquina, que não aceita conexão.
portas_ok="${PICSAUDE_VIGIA_PORTAS_OK:-22 80 443 68 546}"
portas_estranhas="$(ss -H -tuln 2>/dev/null | awk '{print $5}' \
  | grep -vE '^(127\.|\[::1\]|::1|\[?fe80)' \
  | sed -E 's/.*:([0-9]+)$/\1/' | sort -un \
  | grep -vxF -f <(tr ' ' '\n' <<<"$portas_ok") | tr '\n' ' ' || true)"
[ -z "$portas_estranhas" ] || problemas+=("portas inesperadas abertas para fora: $portas_estranhas")

situacao_anterior="$(cat "$PICSAUDE_ESTADO/vigia" 2>/dev/null || echo ok)"

if [ ${#problemas[@]} -eq 0 ]; then
  if [ "$situacao_anterior" != ok ]; then
    alertar "a demo voltou ao normal."
  fi
  echo ok > "$PICSAUDE_ESTADO/vigia"
  pingar "${PICSAUDE_PING_VIGIA_URL:-}"
  exit 0
fi

msg="$(IFS='; '; echo "${problemas[*]}")"
if [ "$situacao_anterior" = ok ]; then
  alertar "problema na demo: $msg"
else
  log "problema continua: $msg"
fi
echo falha > "$PICSAUDE_ESTADO/vigia"
pingar "${PICSAUDE_PING_VIGIA_URL:-}" /fail
exit 1
