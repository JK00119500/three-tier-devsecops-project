pipeline {
  agent any
  environment {
    // Set these to your environment
    REGISTRY = "localhost:5000"                      // or your ECR repo URI (account.dkr.ecr.region.amazonaws.com)
    IMAGE_NAME = "mern-backend"
    IMAGE_TAG = "${env.BUILD_NUMBER}"
    INFRA_REPO = "git@github.com:your-user/your-infra-repo.git"
    INFRA_REPO_SSH = "git@github.com:your-user/your-infra-repo.git"
    SONARQUBE_SERVER = "SonarQube"                   // The name you configured in Jenkins Global config
    SONAR_PROJECT_KEY = "mern-backend"
  }

  stages {
    stage('Checkout') {
      steps {
        git url: 'https://github.com/<your-user-or-upstream>/End-to-End-Kubernetes-Three-Tier-DevSecOps-MERN-Stack-Project.git', branch: 'main'
      }
    }

    stage('Install deps & Test') {
      agent { label 'docker' } // optional: run on label with docker installed
      steps {
        dir('backend') {
          sh 'npm ci'
          sh 'npm test || true' // allow tests to fail while developing; set to fail in prod
        }
      }
    }

    stage('SonarQube Analysis') {
      steps {
        dir('backend') {
          withCredentials([string(credentialsId: 'sonar_token', variable: 'SONAR_TOKEN')]) {
            // using sonar-scanner CLI in Docker to avoid installing scanner on Jenkins master
            sh '''
              docker run --rm \
                -e SONAR_HOST_URL=http://<sonarqube-host>:9000 \
                -e SONAR_LOGIN=$SONAR_TOKEN \
                -v $(pwd):/usr/src \
                sonarsource/sonar-scanner-cli \
                -Dsonar.projectKey=${SONAR_PROJECT_KEY} \
                -Dsonar.sources=. \
                -Dsonar.host.url=http://<sonarqube-host>:9000 \
                -Dsonar.login=$SONAR_TOKEN
            '''
          }
        }
      }
    }

    stage('Build Docker Image') {
      steps {
        dir('backend') {
          sh "docker build -t ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} ."
        }
      }
    }

    stage('Trivy Scan') {
      steps {
        sh "trivy image --exit-code 1 --severity HIGH,CRITICAL ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} || true"
        // Remove '|| true' once you want to fail the build on vulnerabilities
      }
    }

    stage('Push Image') {
      steps {
        script {
          if (REGISTRY.contains("amazonaws.com")) {
            // login to ECR (if using ECR)
            withCredentials([usernamePassword(credentialsId: 'aws_credentials', usernameVariable: 'AWS_ACCESS_KEY_ID', passwordVariable: 'AWS_SECRET_ACCESS_KEY')]) {
              sh '''
                aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin ${REGISTRY}
              '''
            }
          } else {
            // local registry (ensure credentials if protected)
            withCredentials([usernamePassword(credentialsId: 'docker_registry', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS')]) {
              sh 'echo $DOCKER_PASS | docker login -u $DOCKER_USER --password-stdin ${REGISTRY}'
            }
          }
          sh "docker push ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
        }
      }
    }

    stage('Update Helm / Manifests (GitOps)') {
      steps {
        // Clone infra repo, update values.yaml or kustomize to new image tag and push
        withCredentials([sshUserPrivateKey(credentialsId: 'git_ssh_key', keyFileVariable: 'SSH_KEY_FILE', passphraseVariable: '', usernameVariable: 'GIT_USER')]) {
          sh '''
            git clone ${INFRA_REPO} infra-repo
            cd infra-repo/helm-charts/backend || cd infra-repo/k8s-manifests
            # Example for helm values
            sed -i "s|repository: .*|repository: ${REGISTRY}/${IMAGE_NAME}|" values.yaml || true
            sed -i "s|tag: .*|tag: ${IMAGE_TAG}|" values.yaml || true
            git add .
            git commit -m "chore: update backend image to ${IMAGE_TAG} [ci skip]" || true
            git push origin main
          '''
        }
      }
    }
  }

  post {
    success {
      echo "Build and push completed: ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
    }
    failure {
      echo "Pipeline failed"
    }
  }
}
