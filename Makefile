.PHONY: help test

IMAGE_ORG ?= cnapcloud
IMAGE_REPOSITORY ?= ${IMAGE_ORG}/kong-oidc
IMAGE_VERSION ?= 3.9.1

help: ## Show this help.
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'

docker-build: ## Build the Docker image without using cache and load it into the local Docker registry.
	docker build --no-cache --load -t $(IMAGE_REPOSITORY):$(IMAGE_VERSION) --progress=plain . 2>&1 | tee build.log
	docker tag $(IMAGE_REPOSITORY):$(IMAGE_VERSION) $(IMAGE_REPOSITORY):latest
	
publish: ##
	BUILDX_NO_DEFAULT_ATTESTATIONS=1 && \
	DOCKER_BUILDKIT=1 && \
	docker buildx build \
	-f Dockerfile \
	--platform linux/amd64,linux/arm64 \
	--no-cache \
	-t  $(IMAGE_REPOSITORY):$(IMAGE_VERSION) \
	--push --progress=plain . 2>&1 | tee build.log
	$(MAKE) clean

LUA_BASE_DIR ?= /usr/local/share/lua/5.1

test: ## Run unit tests using the Docker image, with local sources mounted.
	docker run --rm \
		-v ./kong/plugins/oidc:$(LUA_BASE_DIR)/kong/plugins/oidc:ro \
		-v ./resty/openidc.lua:$(LUA_BASE_DIR)/resty/openidc.lua:ro \
		-v ./test/unit:/test/unit \
		--entrypoint /test/unit/run.sh $(IMAGE_REPOSITORY):$(IMAGE_VERSION)

clean: ## Clean up Docker images and builder cache.
	yes| docker builder prune
