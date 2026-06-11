# GPU Server Monitoring Starter

This project gives you a practical starter stack for monitoring a single lab server with GPUs.

It includes:

- `Prometheus` for scraping and storing metrics
- `Grafana` for dashboards
- `node_exporter` for host metrics such as CPU, RAM, disk, network, load
- `cAdvisor` for Docker container metrics
- `dcgm-exporter` for NVIDIA GPU metrics

Quick start:

```bash
make init
make config
make pull
make up
make ps
```

See the full beginner-friendly guide here:

- [outputs/monitoring-notes.md](/Users/nikolayivanov/Documents/Codex/2026-06-11/gpu-sudo-prometheus-grafana-cpu-gpu/outputs/monitoring-notes.md)
