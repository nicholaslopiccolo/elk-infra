#!/bin/sh
set -e

ES_URL="http://elasticsearch:9200"
ELASTIC_USER="elastic"
ELASTIC_PASS="${ELASTIC_PASSWORD}"

CTO_USER="${CTO_USERNAME}"
TEAM_USER="${TEAM_LEADER_USERNAME}"

LOGSTASH_USER="${LOGSTASH_USERNAME}"
LOGSTASH_PASS="${LOGSTASH_WRITER_PASSWORD}"

wait_for_es() {
  echo "Waiting for Elasticsearch..."
  until curl -s -k -u "${ELASTIC_USER}:${ELASTIC_PASS}" "${ES_URL}/_cluster/health" >/dev/null; do
    sleep 5
  done
  echo "Elasticsearch is up."
}

create_role_if_missing() {
  ROLENAME="$1"
  ROLE_JSON="$2"

  echo "Checking role ${ROLENAME}..."
  if curl -s -k -u "${ELASTIC_USER}:${ELASTIC_PASS}" \
    "${ES_URL}/_security/role/${ROLENAME}" | grep -q "\"${ROLENAME}\""; then
    echo "Role ${ROLENAME} already exists, skipping."
    return
  fi

  echo "Creating role ${ROLENAME}..."
  curl -s -k -u "${ELASTIC_USER}:${ELASTIC_PASS}" \
    -X POST "${ES_URL}/_security/role/${ROLENAME}" \
    -H "Content-Type: application/json" \
    -d "${ROLE_JSON}"
  echo ""
}


create_user_if_missing() {
  USERNAME="$1"
  ROLES_JSON="$2"

  echo "Checking user ${USERNAME}..."
  if curl -s -k -u "${ELASTIC_USER}:${ELASTIC_PASS}" \
    "${ES_URL}/_security/user/${USERNAME}" | grep -q '"username"'; then
    echo "User ${USERNAME} already exists, skipping."
    return
  fi

  echo "Creating user ${USERNAME}..."
  curl -s -k -u "${ELASTIC_USER}:${ELASTIC_PASS}" \
    -X POST "${ES_URL}/_security/user/${USERNAME}" \
    -H "Content-Type: application/json" \
    -d "${ROLES_JSON}"
  echo ""
}

wait_for_es

# Ruolo per Logstash: scrittura sugli indici bitargs-logs-*
create_role_if_missing "logstash_writer" "{
  \"cluster\": [\"monitor\", \"manage_ilm\"],
  \"indices\": [
    {
      \"names\": [\"bitargs-logs-*\",
                 \".ds-bitargs-logs-*\"
      ],
      \"privileges\": [\"write\", \"create_index\", \"create\", \"view_index_metadata\"]
    }
  ]
}"

# CTO: accesso completo in Kibana e sui dati
create_user_if_missing "${CTO_USER}" "{
  \"password\": \"CHANGE_ME_STRONG_CTO\",
  \"roles\": [\"superuser\"],
  \"full_name\": \"CTO BitArgs\",
  \"email\": \"${CTO_USER}\"
}"

# Team leader: ad es. lettura dati + gestione dashboard
create_user_if_missing "${TEAM_USER}" "{
  \"password\": \"CHANGE_ME_STRONG_TEAM\",
  \"roles\": [\"kibana_admin\", \"monitoring_user\"],
  \"full_name\": \"Team Leader BitArgs\",
  \"email\": \"${TEAM_USER}\"
}"

# Logstash writer: scrittura dati da Logstash
create_user_if_missing "${LOGSTASH_USER}" "{
  \"password\": \"${LOGSTASH_PASS}\",
\"roles\": [\"logstash_writer\"],
\"full_name\": \"Logstash Writer\",
  \"email\": \"${LOGSTASH_USER}\"
}"

echo "User bootstrap completed."