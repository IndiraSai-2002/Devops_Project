# End-to-End DevOps CI/CD Project

A beginner-friendly example of a Flask application moving from source code to a tested Docker image and a three-replica Kubernetes deployment. The local learning path uses Minikube. Terraform examples introduce local state and a deliberately small AWS ECR resource.

**Suggested GitHub repository description:** End-to-end DevOps learning project with Jenkins CI/CD, Docker, Kubernetes, Terraform, Prometheus, Grafana, and automated security scanning.

> **AWS cost and safety:** The Terraform examples can create billable ECR, VPC, EKS, IAM, and EC2 resources. Review current regional costs, the selected account/region, and the Terraform plan, and get explicit approval before running `terraform apply`. No AWS infrastructure has been provisioned for this project.

## Architecture

```mermaid
flowchart LR
    Dev[Developer] -->|push| GH[GitHub repository]
    GH -->|SCM polling| J[Jenkins pipeline]
    J --> C[Checkout]
    C --> T[pytest]
    T --> PA[pip-audit]
    PA --> FS[Trivy source scan]
    FS --> B[Build versioned image]
    B --> IS[Trivy image scan]
    IS --> DH[Docker Hub]
    DH -->|approved image| K[Kubernetes on Minikube]
    K -->|rollout status| J
    K -->|rollback on failure| K
    K -->|Service| User[Local browser]
    K -->|/metrics| P[Prometheus]
    P --> G[Grafana dashboard]
    TF[Terraform] -. after cost approval .-> AWS[AWS ECR and EKS options]
```

See [docs/architecture.md](docs/architecture.md) for the component descriptions and data flow.

## Repository layout

```text
app/                    Flask app and HTTP endpoints
tests/                  pytest unit tests
Dockerfile              Container image definition
Jenkinsfile             CI/CD pipeline
k8s/                    Kubernetes, Prometheus, and Grafana manifests
terraform/local/        Safe local Terraform learning example
terraform/aws/          Optional ECR repository configuration
terraform/aws-eks/      Optional VPC, EKS, IAM, and EC2 worker configuration
scripts/                Small helper scripts
docs/                   Architecture, setup, and troubleshooting
```

## Prerequisites

Use Ubuntu 22.04/24.04 in WSL 2. Install these as you reach each phase rather than installing everything at once:

- Phase 1: Python 3.10+ and `python3-venv`.
- Phase 2: Git and a GitHub account/repository.
- Phase 3: Docker Desktop with WSL integration enabled, or Docker Engine; a Docker Hub account.
- Phase 4: Jenkins and a GitHub repository. The Jenkins host/agent needs Python, Docker CLI access, and `kubectl`.
- Phase 5: Minikube, `kubectl`, and a working container runtime.
- Phase 6: Terraform 1.5+.
- Phase 7: AWS CLI and an AWS account. Prefer short-lived AWS IAM Identity Center (SSO) credentials; never commit credentials.

From WSL, the Windows project directory is typically:

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E"
```

Keeping an active Git workspace in the Windows-mounted drive can be slower than WSL's Linux filesystem. If desired, copy/clone it under `~/projects/` in WSL.

## Phase 1 — Run the Flask app and tests

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E"
python3 --version
sudo apt update
sudo apt install -y python3-venv
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements-dev.txt
python -m pytest -q
python app/app.py
```

The commands check Python, install virtual-environment support, create and activate an isolated Python environment, install app and test dependencies, run the tests, then start the app. In another WSL terminal:

```bash
curl http://127.0.0.1:5000/
curl http://127.0.0.1:5000/health
curl http://127.0.0.1:5000/version
curl http://127.0.0.1:5000/api/info
curl http://127.0.0.1:5000/api/diagnostics
```

`/` is the Release Inspector: it reads live runtime data from the app's API. `/health` reports whether the app responds; `/version` identifies the release; `/api/info` returns the app version, environment, instance hostname, and Python version; `/api/diagnostics` returns process uptime and requests served by that process. Set `APP_VERSION` and `APP_ENV` to change the reported release and environment. Stop the server with Ctrl+C. `requirements.txt` contains runtime dependencies; `requirements-dev.txt` adds test and dependency-audit tools.

The delivery workflow is implemented in `Jenkinsfile`, Docker, Kubernetes, and Terraform configuration. The Jenkins build number is passed into the Docker image as `APP_VERSION`. Flask maps each URL to a Python function, and `jsonify` returns machine-readable JSON. The tests use Flask's in-process test client, so no separate web server is needed to test route behavior.

## Phase 2 — Git and GitHub

This project is already a Git repository on `main` and is published at <https://github.com/IndiraSai-2002/Devops_Project>. To inspect the history in this workspace:

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E"
git status
git log --oneline
```

To start with a fresh clone instead, use:

```bash
git clone https://github.com/IndiraSai-2002/Devops_Project.git
cd Devops_Project
```

`git status` shows changed/untracked files; `add` stages selected changes; `commit` records a snapshot; `log` shows recorded commits. Review `git status` before every commit. `push` sends local commits to GitHub; `pull --ff-only` fetches and applies remote updates only if no merge is needed. GitHub may ask you to authenticate using its browser flow or credential manager; never paste a token into source code or commit it.

Branch and merge practice:

```bash
git switch -c feature/add-home-copy
# edit app/app.py, then:
git add app/app.py
git commit -m "Improve home page copy"
git switch main
git pull --ff-only
git merge --no-ff feature/add-home-copy
git push
```

A branch is an isolated line of work. Merging integrates its commits into another branch. Resolve any conflicts in the affected files, run tests, and commit the resolution.

`.gitignore` keeps virtual environments, caches, local Terraform state, generated output, and secrets out of Git. Do not ignore tracked source/configuration files.

## Phase 3 — Docker

Build and run locally:

```bash
docker build -t devops-flask:1.0.0 .
docker image ls
docker run --name devops-flask -d -p 5000:5000 devops-flask:1.0.0
docker ps
curl http://127.0.0.1:5000/health
docker logs devops-flask
docker stop devops-flask
docker rm devops-flask
```

`build` turns the Dockerfile and build context into an image; each Dockerfile instruction usually creates a cached layer. `-t` gives the image a name and tag. `run -d` starts it in the background; `-p host:container` maps host port 5000 to container port 5000. `ps` lists running containers, `logs` prints application output, `stop` stops a container, and `rm` removes the stopped container. `.dockerignore` keeps tests, Git metadata, and Terraform files out of the build context.

Publish a public learning image (replace the username):

```bash
docker login --username YOUR_DOCKERHUB_USER
docker tag devops-flask:1.0.0 YOUR_DOCKERHUB_USER/devops-flask:1.0.0
docker push YOUR_DOCKERHUB_USER/devops-flask:1.0.0
docker logout
```

Use a Docker Hub access token when prompted; don't put it on the command line or in shell history. The `Dockerfile` uses a slim Python base image, installs only runtime requirements, runs Gunicorn as an unprivileged user, and includes a container health check.

## Phase 4 — Jenkins

Install Jenkins using the current official Ubuntu instructions: <https://www.jenkins.io/doc/book/installing/linux/>. A local WSL Jenkins service must be able to access the Docker daemon and Minikube cluster; configure this deliberately rather than running Jenkins as root. The Jenkins agent also needs `python3`, `python3-venv`, Docker CLI, Git, `kubectl`, and Trivy.

1. In Jenkins, create a Pipeline job and point it at this GitHub repository. Select **Pipeline script from SCM**, Git, and the repository URL.
2. Edit `DOCKERHUB_NAMESPACE` near the top of `Jenkinsfile` to your Docker Hub username.
3. In **Manage Jenkins → Credentials**, add a Username with password credential with ID `dockerhub-creds`. Use the same Docker Hub username and an access token as the password.
4. Ensure the Jenkins service account has Docker daemon access. On Ubuntu, Docker access is effectively root-equivalent; only grant it to a trusted Jenkins account and never expose the daemon publicly.
5. Configure `kubectl` for the Jenkins service account to reach the intended Minikube cluster; test `kubectl get nodes` as that account before running a deployment job.
6. Run the job once manually. The Jenkinsfile polls SCM every two minutes; polling avoids requiring GitHub to reach a private/local WSL network. A public webhook can replace polling if you later provide a securely reachable Jenkins endpoint.

Pipeline stages are checkout, dependency installation, unit tests, Python dependency audit, Trivy source scan, image build, Trivy image scan, Docker Hub push, and Minikube deployment. Image tags include the Jenkins build number plus `latest`; the immutable build-number tag is used for deployment. Credentials are injected only into the steps that need them, not stored in the repository. Install Trivy on the agent and allow it to download its vulnerability database. HIGH or CRITICAL findings fail the build before the image is pushed; scan reports are archived with the build. If a rollout fails and an earlier revision exists, Jenkins restores that revision and still marks the build failed.

If a stage fails, open the Jenkins build's **Console Output** and start with the first failing command. Common causes: missing Python/Docker/kubectl/Trivy on the agent, Docker socket permission denied, wrong credential ID/token, GitHub access failure, or Jenkins using a different kubeconfig/context.

## Phase 5 — Kubernetes with Minikube

Install Minikube and `kubectl` using their official installation guides, then:

```bash
minikube start --cpus=2 --memory=4096
kubectl get nodes
```

Before the first deploy, replace `your-dockerhub-username` in `k8s/deployment.yaml` with your Docker Hub username. Push a matching image first. Then:

```bash
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl get deployments,pods,services
kubectl rollout status deployment/devops-flask
minikube service devops-flask --url
```

Open the URL printed by Minikube. Keep the command running if it creates a tunnel. The Deployment keeps three replicas running, exposes internal Prometheus metrics, and uses readiness/liveness HTTP probes and CPU/memory requests and limits. The Service selects pods by the shared `app: devops-flask` label.

Practice inspection and operations:

```bash
kubectl get pods -o wide
kubectl describe pod POD_NAME
kubectl logs POD_NAME
kubectl scale deployment/devops-flask --replicas=2
kubectl rollout history deployment/devops-flask
kubectl set image deployment/devops-flask flask-app=YOUR_DOCKERHUB_USER/devops-flask:1.0.1
kubectl rollout status deployment/devops-flask
kubectl rollout undo deployment/devops-flask
kubectl delete -f k8s/service.yaml
kubectl delete -f k8s/deployment.yaml
```

Replace `POD_NAME` and image tags with real values. `get` lists resources, `describe` shows events and configuration, `logs` shows container output, `scale` changes replica count, `set image` triggers a rolling update, `rollout undo` rolls back, and `delete` removes resources declared in a manifest.

For `CrashLoopBackOff`, inspect `describe` events and `logs` (including `kubectl logs POD_NAME --previous`); check the startup command, port, and probes. For `ImagePullBackOff`, check image name/tag, registry visibility, and pull credentials. Don't delete pods before collecting events/logs.

## Monitoring with Prometheus and Grafana

The Flask app exposes Prometheus counters and latency histograms at `/metrics`. Keep this endpoint internal to the cluster; the example monitoring setup discovers the app's endpoints in the `default` namespace and grants Prometheus read-only access to endpoint, pod, and service metadata in that namespace.

After deploying the app, deploy the local demo monitoring stack. Set a strong Grafana password in the shell without committing it:

```bash
read -rsp "Grafana admin password: " GRAFANA_ADMIN_PASSWORD
echo
export GRAFANA_ADMIN_PASSWORD
bash scripts/deploy-monitoring.sh
unset GRAFANA_ADMIN_PASSWORD
bash scripts/open-monitoring.sh
```

The helper opens local forwards for the app (`8080`), Prometheus (`9090`), and Grafana (`3000`), generates a small stream of health requests, and waits for a nonzero Prometheus request-rate sample so the graphs have real data. Keep it running while viewing the dashboards; press Ctrl+C to close the forwards.

Open `http://127.0.0.1:3000/d/devops-flask/devops-flask`, sign in as `admin` with the password you entered, and view the **DevOps Flask** dashboard. The graphs refresh every 10 seconds and show request rate, p95 latency, and request status counts. Open `http://127.0.0.1:9090/targets` to inspect Prometheus scraping. These demo manifests use ephemeral Prometheus storage and are not a production monitoring design. Remove them with `kubectl delete -f k8s/monitoring/grafana.yaml` and `kubectl delete -f k8s/monitoring/prometheus.yaml` when finished.

To demonstrate a safe rolling update followed by rollback, deploy a different, known-good image tag in a test cluster:

```bash
bash scripts/demo-kubernetes-rollback.sh devops-flask flask-app YOUR_DOCKERHUB_USER/devops-flask:ANOTHER_KNOWN_GOOD_TAG
kubectl rollout history deployment/devops-flask
kubectl get pods
```

The script requires a different tag, waits for the new rollout to succeed, then undoes that revision and waits for the previous one to become ready. Use only a development cluster where you are authorized to change the deployment.

## Phase 6 — Terraform fundamentals

Start with the local-file example; it creates a harmless file inside this project, not cloud infrastructure. Install Terraform 1.5+ using HashiCorp's official guide: <https://developer.hashicorp.com/terraform/install>.

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/local"
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
terraform output
terraform destroy
```

`init` downloads the declared provider; `fmt` checks canonical formatting; `validate` checks configuration; `plan` previews changes; `apply` creates the local file after confirmation; `output` displays the result; `destroy` removes the resource. Terraform's state file records resources it manages—keep state private, back it up, and never commit it. This example uses local state so no remote backend is required.

## Phase 7 — AWS (optional, cost-gated)

AWS services in the eventual cloud version:

- **IAM:** identities and permissions; use least privilege and short-lived credentials.
- **VPC:** isolated virtual network, subnets, and routing.
- **EC2:** virtual machines; costs depend on instance type, uptime, disks, and data transfer.
- **ECR:** managed container image registry; storage and data transfer can cost money.
- **EKS:** managed Kubernetes control plane plus worker capacity; both incur costs and supporting networking can add costs.

`terraform/aws` creates an ECR repository. `terraform/aws-eks` separately defines a VPC, IAM roles, an EKS cluster, and a two-node EC2 managed node group. The EKS learning network uses public subnets to avoid NAT Gateway charges, and its Kubernetes API is restricted to the required `cluster_admin_cidr`. This is a learning configuration, not a production network design.

An EKS control plane is billed while running; worker EC2 instances, EBS storage, ECR storage, and data transfer can add charges. Review current regional prices with the AWS Pricing Calculator before proceeding. `terraform plan` only previews resources, but still requires working AWS credentials to refresh state. Do not run `terraform apply` until you have reviewed the plan and explicitly approved the estimated costs.

Authenticate with short-lived AWS SSO credentials and verify the account before planning:

```bash
aws configure sso
aws sts get-caller-identity
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/aws"
terraform init
terraform fmt -check
terraform validate
terraform plan
```

After reviewing the ECR plan and approving any storage charges, `terraform apply` in `terraform/aws` creates the registry. The EKS stack has a separate state and must be planned separately:

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/aws-eks"
terraform init
terraform fmt -check
terraform validate
terraform plan -var='cluster_admin_cidr=YOUR_PUBLIC_IP/32'
```

Only after you approve the EKS plan and its costs, create it with:

```bash
terraform apply -var='cluster_admin_cidr=YOUR_PUBLIC_IP/32'
aws eks update-kubeconfig --region us-east-1 --name devops-flask-learning
kubectl get nodes
```

The account running Terraform must have permission to create IAM, VPC, EKS, and EC2 resources. EKS nodes can pull from ECR using their attached read-only policy. To use the app in EKS, push an image to the ECR URL from `terraform/aws` and update the Deployment image; the Jenkins pipeline currently targets Docker Hub for the Minikube learning path.

After the ECR repository exists and the local Docker image has been built, authenticate and push a tagged image:

```bash
ECR_URL="$(terraform -chdir="/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/aws" output -raw ecr_repository_url)"
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "$ECR_URL"
docker tag devops-flask:1.0.0 "$ECR_URL:1.0.0"
docker push "$ECR_URL:1.0.0"
```

Once the EKS cluster is created and connected, use that image and access the ClusterIP Service locally:

```bash
ECR_URL="$(terraform -chdir="/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/aws" output -raw ecr_repository_url)"
sed "s#your-dockerhub-username/devops-flask:latest#$ECR_URL:1.0.0#" \
  "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/k8s/deployment.yaml" | kubectl apply -f -
kubectl apply -f "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/k8s/service.yaml"
kubectl rollout status deployment/devops-flask
kubectl port-forward service/devops-flask 8080:80
```

Open `http://127.0.0.1:8080/health` while port-forward is running. This moves the image workflow from Docker Hub to ECR, but Jenkins still targets Docker Hub; automate the ECR push only after the manual flow is understood and AWS access is configured securely.

When finished, inspect the plan and destroy the EKS stack, then the ECR repository, to stop ongoing charges. ECR image data can require separate cleanup:

```bash
cd "/mnt/c/Users/Admin/Desktop/DevOps ProjectE2E/terraform/aws-eks"
terraform destroy -var='cluster_admin_cidr=YOUR_PUBLIC_IP/32'
cd "../aws"
terraform destroy
```

Never use root account keys or commit credentials/state. No AWS credentials were configured and no AWS plan/apply was run for this project.

## Troubleshooting guide

See [docs/troubleshooting.md](docs/troubleshooting.md) for common local, Docker, Jenkins, Kubernetes, and Terraform symptoms and safe first checks.

## Interview questions to practise

### Phase 1 — Application

- **Why expose a health endpoint?** It gives operators and orchestrators a lightweight way to check whether the application can respond.
- **How do these unit tests avoid running a server?** Flask's test client invokes the app in-process and inspects its HTTP responses.

### Phase 2 — Git

- **What is the difference between `git add` and `git commit`?** `add` selects changes for the next snapshot; `commit` records the staged snapshot in local history.
- **Why work on a branch?** A branch isolates changes so they can be reviewed and tested before merging into the main line.

### Phase 3 — Docker

- **Image vs container?** An image is a packaged template; a container is a running instance of that image.
- **What is a Docker layer?** A cached filesystem/configuration change produced by a Dockerfile instruction; stable earlier layers can speed later builds.

### Phase 4 — Jenkins

- **Why test before pushing an image?** A failed test stops the pipeline early, avoiding publication and deployment of an invalid build.
- **How are Docker Hub credentials protected?** They are stored in Jenkins Credentials and injected only into pipeline steps that require them.

### Phase 5 — Kubernetes

- **Readiness vs liveness probe?** Readiness controls whether a pod receives traffic; liveness detects a stuck process that should be restarted.
- **How do you investigate `ImagePullBackOff`?** Verify the image name/tag, registry access, and pull credentials, then inspect pod events with `kubectl describe`.

### Phase 6 — Terraform

- **What does `terraform plan` do?** It previews changes Terraform intends to make without applying them.
- **Why is state important?** State tracks which real resources correspond to configuration so Terraform can plan updates and removals.

### Phase 7 — AWS

- **What do ECR and EKS provide?** ECR stores container images; EKS provides a managed Kubernetes control plane and connects it to worker capacity.
- **Why review an AWS plan and costs before applying?** Cloud resources can incur ongoing charges; the plan and pricing review help catch unexpected resources before creation.

## Execution evidence and portfolio screenshots

Capture real results from your own successful runs and save them in `docs/screenshots/`. Recommended evidence:

- [Local Release Inspector screenshot](docs/screenshots/release-inspector-local.png), plus passing pytest output and successful `/health` and `/metrics` responses.
- Jenkins stage view showing tests, both security scans, image push, and deployment.
- Kubernetes pods ready after rollout, Grafana dashboard with live metrics, and `kubectl rollout history` before/after the rollback demo.

![Release Inspector reporting a healthy local Flask process](docs/screenshots/release-inspector-local.png)

Never include tokens, passwords, private repository data, or cloud account identifiers. The screenshots and video must come from actual runs; this workspace does not include a running Jenkins or Minikube instance to produce those infrastructure captures.

**Demo video:** Record the running Release Inspector and/or the infrastructure stages from your own environment. Keep the clip short, show real results, and do not expose credentials.

## Current limitations

- GitHub repository creation/push requires your GitHub account and repository URL.
- Apply the suggested repository description in the GitHub repository's **Settings → General → Description**; repository metadata cannot be changed from this local workspace.
- Docker Hub push requires your account and Jenkins credential setup.
- Jenkins-to-Minikube deployment requires the Jenkins service account to have working cluster access and Trivy to be installed on its agent.
- Monitoring and rollback demonstrations require a running Kubernetes cluster and a second known-good image tag.
- AWS ECR is only a Terraform starter; EC2/VPC/EKS are explained but intentionally not provisioned or configured until cloud costs and architecture are approved.
