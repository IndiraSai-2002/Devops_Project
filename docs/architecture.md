# Architecture and component roles

```mermaid
flowchart LR
    Dev[Developer] -->|commit and push| Git[Git and GitHub]
    Git -->|SCM polling| Jenkins[Jenkins]
    Jenkins --> Checkout[Checkout source]
    Checkout --> Tests[Install dependencies and run pytest]
    Tests --> Audit[pip-audit dependency check]
    Audit --> SourceScan[Trivy source and config scan]
    SourceScan --> Build[Build versioned Docker image]
    Build --> ImageScan[Trivy image scan]
    ImageScan --> Push[Push image after scans pass]
    Push --> Hub[Docker Hub]
    Hub --> Deploy[Update Minikube Deployment]
    Deploy --> Pods[Three Flask pods]
    Pods --> Svc[Kubernetes Service]
    Svc --> Browser[Local browser]
    Pods -->|/metrics| Prometheus[Prometheus]
    Prometheus --> Grafana[Grafana dashboard]
    Deploy -->|failed rollout| Rollback[Restore previous revision]
    Rollback --> Pods
    Terraform[Terraform] -. approved, optional .-> ECR[AWS ECR]
    Terraform -. separately approved .-> EKS[AWS VPC and EKS with EC2 workers]
```

## Simple explanation

Git records source changes. GitHub hosts the repository. Jenkins notices changes and runs tests before building a container image. Docker Hub stores that image so Kubernetes can retrieve it. Kubernetes keeps three application pods available behind a Service. Terraform describes infrastructure so it can be reviewed and reproduced.

## Technical view

- The Flask application serves a runtime inspector at `/`, health and version endpoints, `/api/info`, `/api/diagnostics`, and Prometheus metrics at `/metrics` over HTTP port 5000.
- pytest uses Flask's test client; Jenkins fails the pipeline if tests fail.
- Jenkins runs `pip-audit` and Trivy source and image scans; HIGH and CRITICAL findings fail the pipeline. Docker builds a Gunicorn-based image and tags each build with a Jenkins build number.
- Kubernetes Deployment maintains three replicas, probes `/health`, and applies resource requests/limits.
- A ClusterIP Service selects the pods. Minikube's service helper makes it reachable from the developer workstation.
- The optional local monitoring manifests deploy Prometheus and Grafana. Prometheus discovers app endpoints in the `default` namespace with namespaced, read-only RBAC; Grafana provisions a dashboard for request rate, latency, and status counts. Prometheus storage is ephemeral.
- The Jenkins deployment stage restores the previous Deployment revision if a rollout fails and a previous revision is available. The separate rollback demo script performs a successful test update and then explicitly restores the previous revision.
- `terraform/aws` declares an ECR repository; `terraform/aws-eks` separately declares VPC networking, IAM roles, an EKS cluster, and EC2 worker nodes. These cloud resources are optional and must not be applied until costs and the target account/region are reviewed and approved.

## Trust boundaries and secrets

GitHub, Jenkins, Docker Hub, and AWS are separate systems. Jenkins credentials hold the Docker Hub access token; the pipeline injects it at runtime. AWS authentication should use short-lived credentials and least privilege. Never put tokens, passwords, private keys, `.tfstate`, or credential files in Git.
