pipeline {
    agent any

    environment {
        DOCKERHUB_NAMESPACE = 'your-dockerhub-username'
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
    }

    triggers {
        pollSCM('H/2 * * * *')
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Install dependencies') {
            steps {
                sh '''
                    python3 -m venv .venv
                    .venv/bin/python -m pip install --upgrade pip
                    .venv/bin/pip install -r requirements-dev.txt
                '''
            }
        }

        stage('Unit tests') {
            steps {
                sh '.venv/bin/python -m pytest -q --junitxml=junit.xml'
            }
        }

        stage('Audit Python dependencies') {
            steps {
                sh '.venv/bin/pip-audit --strict --format=json --output=pip-audit.json'
            }
        }

        stage('Scan repository') {
            steps {
                sh '''
                    trivy fs \
                      --scanners vuln,misconfig,secret \
                      --severity HIGH,CRITICAL \
                      --exit-code 1 \
                      --format json \
                      --output trivy-fs.json \
                      .
                '''
            }
        }

        stage('Build Docker image') {
            steps {
                sh '''
                    docker build \
                      --build-arg APP_VERSION="$BUILD_NUMBER" \
                      --tag "$DOCKERHUB_NAMESPACE/devops-flask:$BUILD_NUMBER" \
                      --tag "$DOCKERHUB_NAMESPACE/devops-flask:latest" \
                      .
                '''
            }
        }

        stage('Scan Docker image') {
            steps {
                sh '''
                    trivy image \
                      --severity HIGH,CRITICAL \
                      --exit-code 1 \
                      --format json \
                      --output trivy-image.json \
                      "$DOCKERHUB_NAMESPACE/devops-flask:$BUILD_NUMBER"
                '''
            }
        }

        stage('Push Docker image') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKERHUB_USER',
                    passwordVariable: 'DOCKERHUB_TOKEN'
                )]) {
                    sh '''
                        set +x
                        test "$DOCKERHUB_USER" = "$DOCKERHUB_NAMESPACE"
                        printf '%s' "$DOCKERHUB_TOKEN" | \
                          docker login --username "$DOCKERHUB_USER" --password-stdin
                        docker push "$DOCKERHUB_NAMESPACE/devops-flask:$BUILD_NUMBER"
                        docker push "$DOCKERHUB_NAMESPACE/devops-flask:latest"
                        docker logout
                    '''
                }
            }
        }

        stage('Deploy to Minikube') {
            steps {
                sh '''
                    deployment_exists=false
                    if kubectl get deployment devops-flask >/dev/null 2>&1; then
                      deployment_exists=true
                    fi
                    sed "s#your-dockerhub-username/devops-flask:latest#$DOCKERHUB_NAMESPACE/devops-flask:$BUILD_NUMBER#" \
                      k8s/deployment.yaml | kubectl apply -f -
                    kubectl apply -f k8s/service.yaml
                    if ! kubectl rollout status deployment/devops-flask --timeout=180s; then
                      if [ "$deployment_exists" = true ]; then
                        echo "Deployment rollout failed; restoring the previous revision." >&2
                        kubectl rollout undo deployment/devops-flask
                        kubectl rollout status deployment/devops-flask --timeout=180s
                      else
                        echo "Initial rollout failed; no previous revision is available to restore." >&2
                      fi
                      exit 1
                    fi
                '''
            }
        }
    }

    post {
        always {
            junit testResults: 'junit.xml', allowEmptyResults: true
            archiveArtifacts artifacts: 'pip-audit.json,trivy-fs.json,trivy-image.json', allowEmptyArchive: true
        }
        success {
            echo 'CI/CD pipeline completed successfully.'
        }
        failure {
            echo 'Pipeline failed. Review the first failed stage and its console output.'
        }
    }
}
