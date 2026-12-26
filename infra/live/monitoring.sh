#!/bin/bash
set -euo pipefail
dnf install -y docker
systemctl enable --now docker
mkdir -p /opt/monitoring

cat > /opt/monitoring/prometheus.yml <<'YAML'
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: node
    ec2_sd_configs:
      - region: us-east-1
        port: 9100
        filters:
          - name: tag:Role
            values: [web, app]
          - name: instance-state-name
            values: [running]
    relabel_configs:
      - source_labels: [__meta_ec2_tag_Role]
        target_label: role

  - job_name: api
    ec2_sd_configs:
      - region: us-east-1
        port: 4000
        filters:
          - name: tag:Role
            values: [app]
          - name: instance-state-name
            values: [running]
YAML

cat > /opt/monitoring/datasource.yml <<'YAML'
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
YAML

docker network create monitoring
docker run -d --name prometheus --restart always --network monitoring \
  -v /opt/monitoring/prometheus.yml:/etc/prometheus/prometheus.yml:ro \
  prom/prometheus:v3.17.0
docker run -d --name grafana --restart always --network monitoring -p 3000:3000 \
  -v /opt/monitoring/datasource.yml:/etc/grafana/provisioning/datasources/datasource.yml:ro \
  -v grafana-data:/var/lib/grafana \
  grafana/grafana:13.4.1
