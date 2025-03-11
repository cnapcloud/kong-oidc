• PHONY: help

IMAGE_ORG := cnapcloud
IMAGE_REPOSITORY := ${IMAGE_ORG}/kong-oidc
IMAGE_VERSION := 3.9.1
# -$(shell git rev-parse --short=7 HEAD)

help: 
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'

decrypt:

docker-build-mp: decrypt
	BUILDX_NO_DEFAULT_ATTESTATIONS=1 && \
	DOCKER_BUILDKIT=1 && \
	docker buildx build \
	-f  Dockerfile \
	--platform linux/amd64,linux/arm64 \
	--no-cache \
	-t  $(IMAGE_REPOSITORY):$(IMAGE_VERSION) \
	--push --progress=plain . 2>&1 | tee build.log

docker-build: decrypt
	docker build --no-cache --load -t $(IMAGE_REPOSITORY):$(IMAGE_VERSION) --progress=plain . 2>&1 | tee build.log
	docker tag $(IMAGE_REPOSITORY):$(IMAGE_VERSION) $(IMAGE_REPOSITORY):latest
	
docker-build-quick:
	docker build -f Dockerfile-quick --no-cache --load -t $(IMAGE_REPOSITORY):$(IMAGE_VERSION)-quick --progress=plain . 2>&1 | tee build.log

test: decrypt
	docker run --rm -v ./test/unit:/test/unit --entrypoint /test/unit/run.sh kong-oidc

docker-push:
	yes| docker builder prune	
	docker push $(IMAGE_REPOSITORY):$(IMAGE_VERSION)

clean:
