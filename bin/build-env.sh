#!/bin/bash
export INTEGRATION_PATH=./test/integration
. ${INTEGRATION_PATH}/.env
. ${INTEGRATION_PATH}/_network_functions

(set -e
  (set -x
    # Tear down environment if it is running
    docker-compose -f ${INTEGRATION_PATH}/docker-compose.yml down 
    docker-compose -f ${INTEGRATION_PATH}/docker-compose.yml up -d postgres_db redis
  )

  _wait_for_listener localhost:${KONG_DB_PORT}
  _wait_for_listener localhost:${KONG_SESSION_STORE_PORT}

  (set -x
    docker-compose -f ${INTEGRATION_PATH}/docker-compose.yml run --rm kong kong migrations bootstrap
    docker-compose -f ${INTEGRATION_PATH}/docker-compose.yml up -d
  )

  _wait_for_endpoint http://localhost:${KONG_HTTP_ADMIN_PORT}
  _wait_for_endpoint http://localhost:${KEYCLOAK_PORT}

  (set -x
    python3 -m venv .venv
    source .venv/bin/activate
    pip3 install -r ${INTEGRATION_PATH}/requirements.txt
    python3 ${INTEGRATION_PATH}/setup.py
  )
)