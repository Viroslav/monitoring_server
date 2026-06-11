COMPOSE := docker compose
ENV_FILE := .env
ENV_EXAMPLE := .env.example
SERVICES := prometheus grafana node-exporter cadvisor dcgm-exporter

.PHONY: help init config pull up ps logs logs-gpu logs-prometheus logs-grafana restart down clean

help:
	@echo "Targets:"
	@echo "  make init            - create .env from .env.example if needed"
	@echo "  make config          - validate docker compose configuration"
	@echo "  make pull            - pull images"
	@echo "  make up              - start the monitoring stack in background"
	@echo "  make ps              - show container status"
	@echo "  make logs            - show logs for all services"
	@echo "  make logs-gpu        - show dcgm-exporter logs"
	@echo "  make logs-prometheus - show Prometheus logs"
	@echo "  make logs-grafana    - show Grafana logs"
	@echo "  make restart         - restart all services"
	@echo "  make down            - stop and remove containers"
	@echo "  make clean           - stop stack and remove volumes"

init:
	@if [ -f "$(ENV_FILE)" ]; then \
		echo "$(ENV_FILE) already exists"; \
	else \
		cp "$(ENV_EXAMPLE)" "$(ENV_FILE)"; \
		echo "Created $(ENV_FILE). Edit GF_SECURITY_ADMIN_PASSWORD before production use."; \
	fi

config:
	$(COMPOSE) config

pull:
	$(COMPOSE) pull

up:
	$(COMPOSE) up -d

ps:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs --tail=200

logs-gpu:
	$(COMPOSE) logs --tail=200 dcgm-exporter

logs-prometheus:
	$(COMPOSE) logs --tail=200 prometheus

logs-grafana:
	$(COMPOSE) logs --tail=200 grafana

restart:
	$(COMPOSE) restart

down:
	$(COMPOSE) down

clean:
	$(COMPOSE) down -v
