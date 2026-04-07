#!/bin/bash
(set -ex
 make docker-build-quick
 make test
)

echo "Done"