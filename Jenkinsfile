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
                    sed "s#your-dockerhub-username/devops-flask:latest#$DOCKERHUB_NAMESPACE/devops-flask:$BUILD_NUMBER#" \
                      k8s/deployment.yaml | kubectl apply -f -
                    kubectl apply -f k8s/service.yaml
                    kubectl rollout status deployment/devops-flask --timeout=180s
                '''
            }
        }
    }

    post {
        always {
            junit testResults: 'junit.xml', allowEmptyResults: true
        }
        success {
            echo 'CI/CD pipeline completed successfully.'
        }
        failure {
            echo 'Pipeline failed. Review the first failed stage and its console output.'
        }
    }
}
