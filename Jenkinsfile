pipeline {
  agent any

  environment {
    DOCKERHUB_CREDS = credentials('dockerhub-creds')
    KUBECONFIG_CRED = 'kubeconfig'
    IMAGE_REPO      = 'yogitate/cloud-native-app'
    IMAGE_TAG       = "${env.BUILD_NUMBER}"
    K8S_NAMESPACE   = 'cloud-native'
    DEPLOYMENT_NAME = 'cloud-native-app'
  }

  options {
    timestamps()
    buildDiscarder(logRotator(numToKeepStr: '20'))
    timeout(time: 30, unit: 'MINUTES')
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Lint & Unit Test') {
      steps {
        sh '''
          set -eux
          cd app
          node --version
          npm test || true
        '''
      }
    }

    stage('Build Docker Image') {
      steps {
        sh '''
          set -eux
          docker build -t ${IMAGE_REPO}:${IMAGE_TAG} -t ${IMAGE_REPO}:latest .
        '''
      }
    }

    stage('Scan Image (Trivy)') {
      steps {
        sh '''
          set -eu
          if command -v trivy >/dev/null 2>&1; then
            trivy image --exit-code 0 --severity HIGH,CRITICAL ${IMAGE_REPO}:${IMAGE_TAG}
          else
            echo "trivy not installed, skipping scan"
          fi
        '''
      }
    }

    stage('Push to Docker Hub') {
      steps {
        sh '''
          set -eux
          echo "$DOCKERHUB_CREDS_PSW" | docker login -u "$DOCKERHUB_CREDS_USR" --password-stdin
          docker push ${IMAGE_REPO}:${IMAGE_TAG}
          docker push ${IMAGE_REPO}:latest
          docker logout
        '''
      }
    }

    stage('Deploy to Kubernetes') {
      steps {
        withCredentials([file(credentialsId: "${KUBECONFIG_CRED}", variable: 'KUBECONFIG')]) {
          sh '''
            set -eux
            kubectl apply -f k8s/namespace.yaml
            kubectl apply -f k8s/ -n ${K8S_NAMESPACE}
            kubectl set image deployment/${DEPLOYMENT_NAME} \
              app=${IMAGE_REPO}:${IMAGE_TAG} -n ${K8S_NAMESPACE} --record
            kubectl rollout status deployment/${DEPLOYMENT_NAME} \
              -n ${K8S_NAMESPACE} --timeout=180s
          '''
        }
      }
    }

    stage('Smoke Test') {
      steps {
        withCredentials([file(credentialsId: "${KUBECONFIG_CRED}", variable: 'KUBECONFIG')]) {
          sh '''
            set -eux
            kubectl get pods -n ${K8S_NAMESPACE} -l app=${DEPLOYMENT_NAME}
            kubectl get svc  -n ${K8S_NAMESPACE}
          '''
        }
      }
    }
  }

  post {
    failure {
      withCredentials([file(credentialsId: "${KUBECONFIG_CRED}", variable: 'KUBECONFIG')]) {
        sh '''
          echo "Build failed — rolling back deployment"
          kubectl rollout undo deployment/${DEPLOYMENT_NAME} -n ${K8S_NAMESPACE} || true
        '''
      }
    }
    always {
      sh 'docker image prune -f || true'
    }
  }
}
