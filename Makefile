SHELL := /usr/bin/env bash
REGISTRY_HOST_PORT ?= 5001
REGISTRY ?= 127.0.0.1:$(REGISTRY_HOST_PORT)
DOCKER_PLATFORM ?=
DOCKER_PLATFORMS ?= linux/amd64,linux/arm64

.PHONY: setup-dev setup-prod teardown-local package-airgap-bundle offline-bundle airgap-bootstrap offline-setup terraform-import-cluster-state terraform-import-namespaces fix-kubeconfig registry cluster-dev cluster-prod build-dev build-prod build-agent-dev build-agent-prod digest-dev digest-prod digest-agent-dev digest-agent-prod configure-dev configure-prod configure-dev-agent configure-prod-agent grafana stop-grafana fmt

# Full local dev path (registry → cluster → charts → builds → tfvars → terraform apply -auto-approve).
setup-dev:
	bash ./scripts/setup-dev.sh

# Prod-like stack on k3d llm-prod (port 8081); registry + charts shared with dev.
setup-prod:
	bash ./scripts/setup-prod.sh

teardown-local:
	bash ./scripts/teardown-local.sh

# Pack repo + vendored charts + terraform provider mirror + exported images into dist/airgap-bundle-<stamp>/ (after setup-dev).
package-airgap-bundle:
	bash ./scripts/package-airgap-bundle.sh

# Alias — run once after `make setup-dev`, then copy `dist/airgap-bundle-*` to the offline machine.
offline-bundle: package-airgap-bundle

# Run inside unpacked bundle: .../dist/airgap-bundle-*/air-gapped-llm/ — loads ../images.tar, registry, push, tfvars, cluster, terraform apply.
airgap-bootstrap:
	bash ./scripts/airgap-bootstrap.sh

# Alias — single command on the air-gapped host (same as airgap-bootstrap).
offline-setup: airgap-bootstrap

# After `terraform init`: import namespaces + Helm releases into state when the cluster already has them (reuse / stale tfstate).
terraform-import-cluster-state:
	./scripts/terraform-import-cluster-state.sh

terraform-import-namespaces: terraform-import-cluster-state

# Patch k3d kubeconfig API URL from https://0.0.0.0:<port> -> https://127.0.0.1:<port> (fixes TLS/watch flakes on Docker Desktop macOS).
fix-kubeconfig:
	bash ./scripts/fix-k3d-kubeconfig-api.sh k3d-llm-dev

registry:
	REGISTRY_HOST_PORT=$(REGISTRY_HOST_PORT) ./scripts/create-registry.sh

cluster-dev:
	./scripts/create-cluster.sh dev

cluster-prod:
	./scripts/create-cluster.sh prod

build-dev:
	REGISTRY=$(REGISTRY) DOCKER_PLATFORM=$(DOCKER_PLATFORM) DOCKER_PLATFORMS=$(DOCKER_PLATFORMS) ./scripts/build-model-image.sh Qwen/Qwen2.5-0.5B-Instruct vllm-dev 0.1.0

build-prod:
	REGISTRY=$(REGISTRY) DOCKER_PLATFORM=$(DOCKER_PLATFORM) DOCKER_PLATFORMS=$(DOCKER_PLATFORMS) ./scripts/build-model-image.sh TinyLlama/TinyLlama-1.1B-Chat-v1.0 vllm-prod 0.1.0

build-agent-dev:
	REGISTRY=$(REGISTRY) DOCKER_PLATFORMS=$(DOCKER_PLATFORMS) ./scripts/build-agent-image.sh diagnostic-agent-dev 0.1.0

build-agent-prod:
	REGISTRY=$(REGISTRY) DOCKER_PLATFORMS=$(DOCKER_PLATFORMS) ./scripts/build-agent-image.sh diagnostic-agent-prod 0.1.0

digest-dev:
	./scripts/resolve-digest.sh $(REGISTRY)/vllm-dev:0.1.0

digest-prod:
	./scripts/resolve-digest.sh $(REGISTRY)/vllm-prod:0.1.0

digest-agent-dev:
	./scripts/resolve-digest.sh $(REGISTRY)/diagnostic-agent-dev:0.1.0

digest-agent-prod:
	./scripts/resolve-digest.sh $(REGISTRY)/diagnostic-agent-prod:0.1.0

configure-dev:
	REGISTRY=$(REGISTRY) ./scripts/write-tfvars.sh dev vllm-dev qwen2.5-0.5b-instruct

configure-prod:
	REGISTRY=$(REGISTRY) ./scripts/write-tfvars.sh prod vllm-prod tinyllama-1.1b-chat

configure-dev-agent:
	REGISTRY=$(REGISTRY) ./scripts/write-tfvars.sh dev vllm-dev qwen2.5-0.5b-instruct diagnostic-agent-dev

configure-prod-agent:
	REGISTRY=$(REGISTRY) ./scripts/write-tfvars.sh prod vllm-prod tinyllama-1.1b-chat diagnostic-agent-prod

grafana:
	./scripts/port-forward-grafana.sh

stop-grafana:
	./scripts/stop-grafana-port-forward.sh

fmt:
	terraform -chdir=infra/envs/dev fmt
	terraform -chdir=infra/envs/prod fmt
	terraform -chdir=infra/modules/llm-stack fmt
