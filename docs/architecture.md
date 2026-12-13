# Architecture and component roles

```mermaid
flowchart LR
    Dev[Developer] -->|commit and push| Git[Git and GitHub]
    Git -->|SCM polling| Jenkins[Jenkins]
    Jenkins --> Checkout[Checkout source]
    Checkout --> Tests[Install dependencies and run pytest]
    Tests --> Build[Build Docker image]
    Build --> Push[Push versioned image]
    Push --> Hub[Docker Hub]
    Push --> Deploy[Update Minikube Deployment]
    Hub --> Deploy
    Deploy --> Pods[Three Flask pods]
    Pods --> Svc[Kubernetes Service]
    Svc --> Browser[Local browser]
    Terraform[Terraform] -. approved, optional .-> ECR[AWS ECR]
    Terraform -. separately approved .-> EKS[AWS VPC and EKS with EC2 workers]
```

## Simple explanation

Git records source changes. GitHub hosts the repository. Jenkins notices changes and runs tests before building a container image. Docker Hub stores that image so Kubernetes can retrieve it. Kubernetes keeps three application pods available behind a Service. Terraform describes infrastructure so it can be reviewed and reproduced.

## Technical view

- The Flask application serves a runtime inspector at `/`, health and version endpoints, plus `/api/info` and `/api/diagnostics` over HTTP port 5000.
- pytest uses Flask's test client; Jenkins fails the pipeline if tests fail.
- Docker builds a Gunicorn-based image and tags each build with a Jenkins build number.
- Kubernetes Deployment maintains three replicas, probes `/health`, and applies resource requests/limits.
- A ClusterIP Service selects the pods. Minikube's service helper makes it reachable from the developer workstation.
- `terraform/aws` declares an ECR repository; `terraform/aws-eks` separately declares VPC networking, IAM roles, an EKS cluster, and EC2 worker nodes. These cloud resources are optional and must not be applied until costs and the target account/region are reviewed and approved.

## Trust boundaries and secrets

GitHub, Jenkins, Docker Hub, and AWS are separate systems. Jenkins credentials hold the Docker Hub access token; the pipeline injects it at runtime. AWS authentication should use short-lived credentials and least privilege. Never put tokens, passwords, private keys, `.tfstate`, or credential files in Git.
