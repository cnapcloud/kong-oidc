#!/bin/bash
export INTEGRATION_PATH=./test/integration
docker-compose -f $INTEGRATION_PATH/docker-compose.yml down