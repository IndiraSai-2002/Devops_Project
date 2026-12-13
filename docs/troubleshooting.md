# Troubleshooting checklist

Start by reproducing the issue and collecting the first useful error message. Avoid deleting resources before collecting logs and events.

## Python and pytest

- `python3: command not found`: install Python 3 with your Ubuntu package manager.
- `No module named flask` or `pytest`: activate `.venv` and run `python -m pip install -r requirements-dev.txt`.
- Port 5000 already in use: stop the other process or run the app on another port for local testing.
- Failing route test: run `python -m pytest -q -vv` and inspect the assertion and app response.

## Docker

- Cannot connect to the Docker daemon: start Docker Desktop/Engine and check WSL integration or daemon permissions.
- Build fails while installing dependencies: check network access and package names in `requirements.txt`.
- Container exits: inspect `docker ps -a` and `docker logs devops-flask`.
- Host port unavailable: choose a different host port, e.g. `-p 5001:5000`, and request port 5001.
- Docker Hub push denied: confirm the username, repository, and access-token permissions; run `docker login` again.

## Jenkins

- `docker: not found`: install Docker CLI on the Jenkins agent and make sure its PATH includes it.
- Permission denied on Docker socket: grant access only to the trusted Jenkins service account and restart Jenkins; Docker group membership is highly privileged.
- `pytest` not found: check that dependency installation succeeded and that the test stage uses `.venv/bin/python`.
- Credentials lookup failure: verify the exact Jenkins credential ID `dockerhub-creds` and credential type.
- GitHub polling does not start a build: confirm the initial build succeeded, the job is configured as Pipeline from SCM, and polling is enabled.
- `kubectl` points to the wrong cluster: check `kubectl config current-context` and `kubectl get nodes` as the Jenkins service account.

## Kubernetes

```bash
kubectl get pods -o wide
kubectl describe pod POD_NAME
kubectl logs POD_NAME
kubectl logs POD_NAME --previous
kubectl get events --sort-by=.metadata.creationTimestamp
```

- `CrashLoopBackOff`: read current and previous logs, inspect pod events and probes, verify the command and required environment/configuration.
- `ImagePullBackOff`: verify exact image and tag; ensure the registry is reachable and the image is public or an image pull secret is configured.
- Pod remains `Pending`: inspect events for insufficient CPU/memory or scheduling constraints; check Minikube resources.
- Service has no endpoints: compare Service selector labels with pod labels using `kubectl describe service devops-flask`.
- Readiness probe fails: request `/health` inside the container and verify the app listens on `0.0.0.0:5000`.

## Terraform and AWS

- Provider initialization fails: check internet access and provider source/version; rerun `terraform init` after reviewing configuration changes.
- `terraform validate` reports syntax/type errors: fix those before planning.
- AWS authentication fails: confirm the intended SSO profile/session with `aws sts get-caller-identity`.
- Plan shows unexpected resources or replacements: stop; inspect the plan, workspace, variables, provider region, and state. Do not apply a plan you do not understand.
- Never delete or commit Terraform state as a troubleshooting shortcut. Back it up and understand the resource impact first.
