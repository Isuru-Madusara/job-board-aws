# Job Board on AWS

A 3-tier web application on AWS, built with Terraform and monitored with Prometheus and Grafana.

![Architecture](docs/architecture.jpeg)

## What it does

Users can search jobs, post a job and apply for one. The app is small on purpose. The focus is the infrastructure around it.

![Job Board](docs/site.png)

## Architecture

| Tier | Runs on | Access |
|---|---|---|
| Web | Nginx in Docker, 2 EC2 servers | Only from the external load balancer |
| App | Node.js API in Docker, 2 EC2 servers | Only from the internal load balancer |
| Database | RDS MySQL 8.4 | Only from the app servers |

- The VPC has 6 subnets across 2 Availability Zones.
- The database subnets have no internet route.
- The database password is stored in AWS Secrets Manager, not in the code.
- No SSH port is open. Server access uses AWS Session Manager.
- Terraform state is stored in S3 with locking.

## Monitoring and alerts

Prometheus finds the servers by their EC2 tags, so new servers appear without any config change.

| Alert | Rule |
|---|---|
| High error rate | More than 5% of API requests fail for 5 minutes |
| High CPU | CPU above 90% for 5 minutes |

![Grafana](docs/grafana.png)
![Slack alert](docs/slack-firing.png)

## Failure test

I terminated one app server while sending requests.

- 24 of 26 requests succeeded, 2 timed out.
- Errors stopped after about 20 seconds with no manual action.
- Auto Scaling launched a replacement server.

Details: [docs/failure-test.md](docs/failure-test.md)

## Problems I solved

| Problem | Cause | Fix |
|---|---|---|
| API could not log in to MySQL 8.4 | The driver refuses to fetch the server's public key without TLS | TLS to RDS on AWS, and an explicit setting for local use only |
| Auto Scaling failed on the first deploy | The AWS service role was new and not ready yet | Checked the plan and applied again |
| Port 8080 already in use | Another program on my laptop | Changed the local port to 8081 |

## Run it locally

```bash
echo 'DB_PASSWORD=choose-your-own' > .env
docker compose up --build -d
```

Open http://localhost:8081

## Deploy to AWS

This costs money while it runs, roughly $0.20-0.25 per hour.

```bash
# 1. State bucket and image repositories
cd infra/base
terraform init && terraform apply

# 2. Build and push the images
cd ../..
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REGISTRY=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $REGISTRY
docker build --platform linux/amd64 -t $REGISTRY/jobs-api:latest app/api
docker build --platform linux/amd64 -t $REGISTRY/jobs-web:latest app/web
docker push $REGISTRY/jobs-api:latest
docker push $REGISTRY/jobs-web:latest

# 3. Everything else
cd infra/live
terraform init -backend-config="bucket=job-board-tfstate-$ACCOUNT"
terraform apply
```

Remove it with `terraform destroy` in `infra/live`.

## Known limits and next steps

- One NAT Gateway and a single-AZ database are single points of failure. I chose them to reduce cost.
- The site uses HTTP only and has no login.
- Alerts are created in the Grafana UI and exported to `docs/alert-rules.yaml`.
- Next: HTTPS, Multi-AZ RDS, a CI/CD pipeline, logs and traces.
