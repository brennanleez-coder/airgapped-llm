# Air-Gapped LLM on k3d

OpenAI-compatible inference on Kubernetes via Terraform + Helm. Runs on a laptop with k3d, or you can ship an offline bundle and stand it up somewhere without pulling from the public internet.


## Versions

What I tested against — yours might differ a bit; try to keep kubectl in the same minor ballpark as the cluster.

| Component | Version |
| --- | --- |
| Docker | 27.5.1 |
| k3d | v5.7.5 |
| k3s node image | `rancher/k3s:v1.31.5-k3s1` (`scripts/create-cluster.sh`) |
| Kubernetes API | v1.31.5+k3s1 |
| kubectl | v1.31.5 |
| Helm | v3.17.1 |
| Terraform | `>= 1.5.0` (`infra/envs/dev/versions.tf`) |
| Terraform Helm provider | `hashicorp/helm ~> 2.17` |
| Terraform Kubernetes provider | `hashicorp/kubernetes ~> 2.35` |
| Python base image | `python:3.11-slim` (inference + diagnostic agent images) |
| App image tag | `0.1.0` (Makefile `build-*` targets) |
| Dev model (build arg) | `Qwen/Qwen2.5-0.5B-Instruct` |
| Prod model (build arg) | `TinyLlama/TinyLlama-1.1B-Chat-v1.0` |
| `kube-prometheus-stack` chart | `69.2.0` (`scripts/fetch-offline-charts.sh`, `PROM_STACK_VERSION`) |
| `prometheus-adapter` chart | `4.14.1` (`PROM_ADAPTER_VERSION`) |
| `loki-stack` chart | `2.10.2` (`LOKI_STACK_VERSION`) |

To bump charts when pulling: set `PROM_STACK_VERSION`, `PROM_ADAPTER_VERSION`, `LOKI_STACK_VERSION` (see `fetch-offline-charts.sh`).

---

## Local development

One shot — registry, cluster, charts, image builds, tfvars, then terraform apply with `-auto-approve`:

```bash
make setup-dev
```

Or

1. `make registry` — host hits `127.0.0.1:5001`, cluster sees `k3d-llm-registry:5000`  
2. `make cluster-dev` — k3d cluster `llm-dev`  
3. `./scripts/fetch-offline-charts.sh` — fills `vendor/` with chart tarballs  
4. `make build-dev` and `make build-agent-dev` — inference + diagnostic agent images  
5. `make configure-dev-agent`, then `terraform -chdir=infra/envs/dev init -upgrade` and `terraform -chdir=infra/envs/dev apply`

Quick curl

```bash
curl http://localhost:8080/v1/chat/completions \
  -H 'Host: llm-dev.localhost' \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen2.5-0.5b-instruct","messages":[{"role":"user","content":"Say hello."}],"max_tokens":32}'
```

Extras: `make grafana` opens dashboards at http://localhost:3000. `make teardown-local` nukes registry/clusters/state when done



### Prod-like cluster (`llm-prod`)

Same pipeline as dev but pointed at `llm-prod`, TinyLlama, `infra/envs/prod`, ingress on port 8081 (`llm-prod.localhost`):

```bash
make setup-prod
```

Hand-rolled version: `make registry && make cluster-prod`, then `build-prod`, `build-agent-prod`, `configure-prod-agent`, `terraform -chdir=infra/envs/prod init -upgrade`, `terraform -chdir=infra/envs/prod apply`. Dev and prod stacks can live side by side — separate k3d clusters, different LB ports.


```bash
DOCKER_PLATFORMS= make build-dev
DOCKER_PLATFORMS= make build-agent-dev
```

(Empty `DOCKER_PLATFORMS` tells the scripts to use a normal `docker build` / single push — whatever matches your Docker host.)


---

## Air-gapped environment

While you still have internet:

1. `make setup-dev` — builds images, runs terraform apply once so you know it works  
2. `make offline-bundle` — drops `dist/airgap-bundle-<timestamp>/` with the repo copy, `images.tar`, terraform provider mirror, `README-OFFLINE.txt`, etc.  
3. Copy that whole folder to the offline machine however your process allows (USB, SCP, whatever).

On the air-gapped box (same toolchain: Docker, k3d, kubectl, Helm, Terraform):

```bash
cd /path/to/airgap-bundle-<timestamp>/air-gapped-llm
make offline-setup
```

That loads images, pushes to the local registry, brings up `k3d llm-dev`, runs terraform init/apply against the bundled provider mirror. If you only want image load + tfvars prep without touching the cluster yet, `SKIP_CLUSTER=1 make offline-setup`.

