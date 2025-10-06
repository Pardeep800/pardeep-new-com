pipeline {
  agent any
  environment {
    AZURE_CLIENT_ID       = credentials('AZURE_CLIENT_ID')
    AZURE_CLIENT_SECRET   = credentials('AZURE_CLIENT_SECRET')
    AZURE_TENANT_ID       = credentials('AZURE_TENANT_ID')
    AZURE_SUBSCRIPTION_ID = credentials('AZURE_SUBSCRIPTION_ID')
    AKS_RESOURCE_GROUP    = 'greenai-rg'
    AKS_CLUSTER_NAME      = 'greenai-aks'
    ACR_NAME              = 'greenairegistry'
    ACR_URL               = 'greenairegistry.azurecr.io'
  }
  options {
    skipStagesAfterUnstable()
    buildDiscarder(logRotator(numToKeepStr: '10'))
    timestamps()
  }
  stages {
    stage('Prune Docker Images') {
      steps {
        sh 'docker image prune -a -f || true'
      }
    }
    stage('Clean Workspace') {
      steps {
        deleteDir() // Clean previous workspace
      }
    }
    stage('Checkout') {
      steps {
        checkout([
          $class: 'GitSCM',
          branches: [[name: '*/devops']],
          userRemoteConfigs: [[
            url: 'git@github.com:Sustaininsight-ExpocityOrg/greenai-monorepo.git',
            credentialsId: 'ssh-github'
          ]]
        ])
      }
    }
    stage('Prepare Logs Directory') {
      steps {
        sh 'mkdir -p logs' // Always create logs dir
      }
    }
    stage('Azure Login') {
      steps {
        sh '''
          az login --service-principal -u $AZURE_CLIENT_ID -p $AZURE_CLIENT_SECRET --tenant $AZURE_TENANT_ID
          az account set --subscription $AZURE_SUBSCRIPTION_ID
        '''
      }
    }
    stage('ACR Login') {
      steps {
        sh 'az acr login --name $ACR_NAME'
      }
    }
    stage('Detect Changed Services') {
      steps {
        script {
          def ALL_SERVICES = [
            'auth-service',
            'notification-service',
            'document-service',
            'project-service',
            'config-service',
            'api-gateway',
            'audit-service'
          ]
          sh 'git fetch origin'
          def changedFiles = sh(script: "git diff --name-only HEAD~1 HEAD", returnStdout: true).trim().split('\n')
          env.CHANGED_SERVICES = ""
          ALL_SERVICES.each { svc ->
            if (changedFiles.any { it.startsWith("services/${svc}/") }) {
              env.CHANGED_SERVICES += "${svc} "
            }
          }
          if (!env.CHANGED_SERVICES?.trim()) {
            env.NO_SERVICE_CHANGE = "true"
            env.CHANGED_SERVICES = "No Service Changed"
            currentBuild.result = 'SUCCESS'
            echo "No backend service changes detected. Skipping build/push/deploy."
            error("No backend service changes detected.")
          } else {
            env.NO_SERVICE_CHANGE = "false"
            echo "Changed services: ${env.CHANGED_SERVICES}"
          }
        }
      }
    }
    stage('Build & Push Changed Services') {
      when { expression { env.CHANGED_SERVICES?.trim() } }
      steps {
        script {
          env.CHANGED_SERVICES.split().each { svc ->
            sh """
              touch logs/build-${svc}.log
              docker build -t $ACR_URL/${svc}:latest -f ./services/${svc}/Dockerfile . | tee logs/build-${svc}.log
              docker push $ACR_URL/${svc}:latest | tee -a logs/build-${svc}.log
            """
          }
        }
      }
    }
    stage('AKS Kubeconfig') {
      steps {
        sh 'az aks get-credentials --resource-group $AKS_RESOURCE_GROUP --name $AKS_CLUSTER_NAME --overwrite-existing'
      }
    }
    stage('Rollout Changed Services') {
      when { expression { env.CHANGED_SERVICES?.trim() } }
      steps {
        script {
          env.CHANGED_SERVICES.split().each { svc ->
            sh "touch logs/build-${svc}.log; kubectl rollout restart deployment/${svc} -n greenai-platform | tee -a logs/build-${svc}.log"
          }
        }
      }
    }
  }
  post {
    always {
      script {
        archiveArtifacts artifacts: 'logs/*.log', allowEmptyArchive: true
      }
    }
    success {
      script {
        def committerName  = sh(script: 'git log -1 --pretty=%an', returnStdout: true).trim()
        def committerEmail = sh(script: 'git log -1 --pretty=%ae', returnStdout: true).trim()
        def safeEmail      = committerEmail ?: 'default.email@yourdomain.com'

        emailext (
         to: "gayatri.fatale@sustaininsight.com,medha.singh@sustaininsight.com,vaibhav.gautam@sustaininsight.com,nirnay.kulshreshtha@sustaininsight.com",
          from: 'jenkins@yourdomain.com',
          subject: "✅ SUCCESS: '${env.JOB_NAME} [${env.BUILD_NUMBER}]'",
          body: """<p>✅ Backend (Monorepo) deployed successfully: '${env.JOB_NAME} [${env.BUILD_NUMBER}]'</p>
                   <p>Changed services: ${env.CHANGED_SERVICES}</p>
                   <p>🔗 <a href=\"${env.BUILD_URL}\">${env.BUILD_URL}</a></p>
                   <p>Committer: ${committerName} (${safeEmail})</p>""",
          mimeType: 'text/html'
        )
      }
    }
    failure {
      script {
        def committerName  = sh(script: 'git log -1 --pretty=%an', returnStdout: true).trim()
        def committerEmail = sh(script: 'git log -1 --pretty=%ae', returnStdout: true).trim()
        def safeEmail      = committerEmail ?: 'default.email@yourdomain.com'
        def buildLogs      = ""
        def failureReason  = "Command or build failure detected on server Please check the logs for details"
        if (env.NO_SERVICE_CHANGE == "true") {
          failureReason = "No Backend service Change please ignore this Failure Warning"
        } else {
          try {
            // Get all log files from logs directory
            def logFiles = sh(script: "find logs -name '*.log' -type f 2>/dev/null || echo ''", returnStdout: true).trim().split('\n')
            if (logFiles && logFiles[0] != '') {
              buildLogs = sh(script: "cat ${logFiles.join(' ')} | tail -n 50", returnStdout: true).trim()
            } else {
              // Fallback to Jenkins console logs
              buildLogs = currentBuild.rawBuild.getLog(50).join('\n')
            }
            // Detect specific failure reasons
            if (buildLogs.contains("ERROR: npm test failed")) {
              failureReason = "Test failure detected: npm test failed"
            } else if (buildLogs.contains("ERROR: npm run build failed")) {
              failureReason = "Build failure detected: npm run build failed"
            } else if (buildLogs.contains("ERROR: rsync failed")) {
              failureReason = "Deployment failure detected: rsync failed"
            } else if (buildLogs.contains("ERROR: npm audit found critical issues")) {
              failureReason = "Security audit failure: npm audit found critical issues"
            }
          } catch (Exception e) {
            buildLogs = "Failed to fetch logs: ${e.getMessage()}"
            failureReason = "Failed to fetch logs: ${e.getMessage()}"
          }
        }
        emailext (
          to: "vaibhav.gautam@sustaininsight.com",
          from: 'jenkins@yourdomain.com',
          subject: "❌ FAILURE: '${env.JOB_NAME} [${env.BUILD_NUMBER}]'",
          body: """<p>❌ Backend (Monorepo) deployment failed: '${env.JOB_NAME} [${env.BUILD_NUMBER}]'</p>
                   <p>Changed services: ${env.CHANGED_SERVICES}</p>
                   <p>🔗 <a href=\"${env.BUILD_URL}\">${env.BUILD_URL}</a></p>
                   <p>Reason: ${failureReason}. Check logs for details.</p>
                   <p>Last 50 lines of logs:</p>
                   <pre>${buildLogs}</pre>
                   <p>Committer: ${committerName} (${safeEmail})</p>""",
          mimeType: 'text/html',
          attachmentsPattern: 'logs/*.log'
        )
      }
    }
  }
} 