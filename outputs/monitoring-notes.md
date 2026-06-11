# Monitoring lab GPU server: practical notes

## 1. What we are building

We are building a small observability stack for one server:

- `Prometheus` collects metrics from exporters.
- `Grafana` reads those metrics from Prometheus and shows dashboards.
- `Exporters` are tiny services that expose metrics in a Prometheus-friendly format.

For your case, the base stack is:

- `node_exporter` for host-level metrics
- `cAdvisor` for Docker containers
- `dcgm-exporter` for NVIDIA GPUs

That covers:

- CPU usage
- RAM usage
- disk space and disk I/O
- network traffic
- system load
- Docker container CPU, memory, filesystem, network
- GPU utilization, memory, temperature, power, PCIe/NVLink-related counters depending on hardware/driver support

## 2. Why these components

### Prometheus

Prometheus periodically calls `/metrics` endpoints and stores time series.

Its role:

- scrape metrics every few seconds
- store historical values
- let Grafana query them
- optionally evaluate alert rules later

Think of it as the metrics database plus scraper.

### Grafana

Grafana does not collect anything by itself in this setup.

Its role:

- connect to Prometheus
- draw graphs
- build dashboards
- define alerts in a friendlier UI if you want later

Think of it as the visualization layer.

### node_exporter

This exporter exposes machine metrics from Linux.

Examples:

- CPU busy/idle/iowait
- RAM used/free/cached
- filesystem fullness
- disk read/write throughput
- network bytes in/out
- load average
- uptime

This is the main exporter for "how the server feels overall".

### cAdvisor

This exporter inspects running containers and exposes per-container metrics.

Examples:

- container CPU usage
- memory usage
- restarts and lifecycle information
- network traffic
- filesystem usage

This is what gives you visibility into Docker workloads separately from the host.

### dcgm-exporter

This exporter exposes NVIDIA GPU metrics through DCGM.

Examples:

- GPU utilization
- memory utilization
- framebuffer memory used
- temperature
- power draw
- clock information
- PCIe throughput
- ECC and XID-related signals on supported devices

This is usually the easiest serious option for Prometheus-style GPU monitoring.

## 3. Architecture in one picture

```mermaid
graph LR
  A["node_exporter"] --> P["Prometheus"]
  B["cAdvisor"] --> P
  C["dcgm-exporter"] --> P
  P --> G["Grafana"]
  U["You in browser"] --> G
```

## 4. Files in this project

- [docker-compose.yml](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/docker-compose.yml)
- [prometheus/prometheus.yml](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/prometheus/prometheus.yml)
- [grafana/provisioning/datasources/prometheus.yml](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/grafana/provisioning/datasources/prometheus.yml)
- [grafana/provisioning/dashboards/dashboards.yml](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/grafana/provisioning/dashboards/dashboards.yml)
- [.env.example](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/.env.example)

## 5. What each service exposes

### `node-exporter:9100`

Important metric families:

- `node_cpu_seconds_total`
- `node_memory_MemAvailable_bytes`
- `node_filesystem_avail_bytes`
- `node_disk_read_bytes_total`
- `node_disk_written_bytes_total`
- `node_network_receive_bytes_total`
- `node_network_transmit_bytes_total`
- `node_load1`, `node_load5`, `node_load15`

### `cadvisor:8080`

Important metric families:

- `container_cpu_usage_seconds_total`
- `container_memory_usage_bytes`
- `container_network_receive_bytes_total`
- `container_network_transmit_bytes_total`
- `container_fs_usage_bytes`

### `dcgm-exporter:9400`

Important metric families often include:

- `DCGM_FI_DEV_GPU_UTIL`
- `DCGM_FI_DEV_MEM_COPY_UTIL`
- `DCGM_FI_DEV_FB_USED`
- `DCGM_FI_DEV_FB_FREE`
- `DCGM_FI_DEV_GPU_TEMP`
- `DCGM_FI_DEV_POWER_USAGE`

Exact metric availability depends on driver, GPU model, and DCGM support.

## 6. What you should install on the server first

Base prerequisites:

1. Docker Engine
2. Docker Compose plugin
3. NVIDIA driver
4. `nvidia-smi` working on the host
5. NVIDIA Container Toolkit so containers can access GPUs

Useful validation commands on the server:

```bash
docker --version
docker compose version
nvidia-smi
```

To validate GPU access from containers:

```bash
docker run --rm --gpus all nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi
```

If that command fails, `dcgm-exporter` will likely fail too, and we should fix GPU container runtime first.

## 7. How to launch the stack

Copy this project to the server and from its directory:

```bash
cp .env.example .env
```

Edit `.env` and set a real Grafana admin password.

Then start:

```bash
docker compose pull
docker compose up -d
```

Check status:

```bash
docker compose ps
```

Check logs if something is unhealthy:

```bash
docker compose logs prometheus
docker compose logs grafana
docker compose logs node-exporter
docker compose logs cadvisor
docker compose logs dcgm-exporter
```

## 8. How to open the UIs

After startup:

- Grafana: `http://YOUR_SERVER_IP:3000`
- Prometheus: `http://YOUR_SERVER_IP:9090`

Grafana default login in this project:

- user: value from `GF_SECURITY_ADMIN_USER`
- password: value from `GF_SECURITY_ADMIN_PASSWORD`

## 9. What to verify first

Open Prometheus and check `Status -> Targets`.

You want all these targets to be `UP`:

- `prometheus`
- `node`
- `cadvisor`
- `gpu`

If `gpu` is down but others are up, the most likely issue is NVIDIA container runtime configuration.

## 10. First useful queries in Prometheus/Grafana

### Host CPU usage percent

```promql
100 * (1 - avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])))
```

### Host RAM usage percent

```promql
100 * (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes))
```

### Disk usage percent by mountpoint

```promql
100 * (1 - (node_filesystem_avail_bytes{fstype!=""} / node_filesystem_size_bytes{fstype!=""}))
```

### Network receive throughput

```promql
sum by(instance) (rate(node_network_receive_bytes_total[5m]))
```

### Per-container CPU usage

```promql
sum by(name) (rate(container_cpu_usage_seconds_total{name!=""}[5m]))
```

### Per-container memory usage

```promql
sum by(name) (container_memory_usage_bytes{name!=""})
```

### GPU utilization

```promql
avg by(gpu) (DCGM_FI_DEV_GPU_UTIL)
```

### GPU memory used

```promql
avg by(gpu) (DCGM_FI_DEV_FB_USED)
```

## 11. Good Grafana dashboards to import

In Grafana, a very practical next step is importing community dashboards.

Search inside Grafana Dashboards for:

- `Node Exporter Full`
- `cAdvisor`
- `NVIDIA DCGM Exporter`
- `Docker and system monitoring`

When importing, point them to the `Prometheus` datasource.

I did not hard-code dashboard JSON files yet because dashboard IDs change over time, and it is cleaner for us to choose them together after your stack is up.

## 12. What this stack does not cover yet

This starter is strong, but there are common add-ons:

- alerts to Telegram/Slack/Email
- logs with Loki + Promtail
- service availability checks with `blackbox_exporter`
- disk SMART health with `smartctl` exporter approaches
- process-level metrics with `process-exporter`
- NVMe-specific health exporters

If your server is important for experiments, the next highest-value additions are usually:

1. alerting
2. logs
3. uptime probes for critical services

## 13. Recommended learning order

If you want to understand the system and not just run it, learn it in this order:

1. Exporters expose `/metrics`
2. Prometheus scrapes those endpoints
3. Prometheus stores time series
4. Grafana queries Prometheus with PromQL
5. Dashboards are just visual layouts over PromQL queries
6. Alerts are rules over PromQL conditions

That mental model makes the whole stack much less mysterious.

## 14. Troubleshooting cheatsheet

### Grafana opens, but no graphs

Likely reasons:

- Prometheus datasource is broken
- targets are down
- time range is too narrow or too recent

### Node metrics exist, but container metrics do not

Likely reasons:

- cAdvisor lacks required mounts
- Docker root directory differs from `/var/lib/docker`

### GPU metrics do not appear

Likely reasons:

- host driver missing or broken
- `nvidia-smi` fails on host
- NVIDIA Container Toolkit not installed
- Docker daemon is not configured for GPU access
- `dcgm-exporter` cannot talk to DCGM libraries/device interfaces

### Disk usage looks weird

Likely reasons:

- pseudo-filesystems are included
- mount filters need tuning for your host

## 15. Suggested next step for us

The best next move is:

1. prepare Docker + NVIDIA runtime on the server
2. launch this stack
3. verify all targets are `UP`
4. import 2-3 good dashboards
5. add alerts

Once you have server access details and know whether Docker/NVIDIA runtime is already installed, we can turn this from a template into a host-specific setup checklist.
