# Alert rules

Both rules run every minute, wait 5 minutes before firing, and notify Slack.

## High error rate: above 5

```promql
100 * (sum(rate(http_requests_total{status=~"5.."}[5m])) or vector(0)) / clamp_min(sum(rate(http_requests_total[5m])), 0.001)
```

## High CPU: above 90

```promql
100 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100
```
