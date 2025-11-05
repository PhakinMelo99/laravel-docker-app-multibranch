// =================================================================
// HELPER FUNCTION: สร้างฟังก์ชันสำหรับส่ง Notification ไปยัง n8n
// การสร้างฟังก์ชันช่วยลดการเขียนโค้ดซ้ำซ้อน (DRY Principle)
// =================================================================

def sendNotificationToN8n(String status, String stageName, String imageTag, String containerName, String hostPort) {
    // ใช้ Jenkins HTTP Request Plugin (ต้องติดตั้งก่อน)
    // หรือใช้ Java URLConnection แทน (fallback) ถ้า httpRequest ไม่ได้ติดตั้ง
    // n8n-webhook คือ Jenkins Secret Text Credential ที่เก็บ URL ของ n8n webhook
    // ต้องสร้าง Credential นี้ใน Jenkins ก่อน ใช้งาน
    // โดยใช้ ID ว่า n8n-webhook
    script {
        withCredentials([string(credentialsId: 'n8n-webhook', variable: 'N8N_WEBHOOK_URL')]) {
            def payload = [
                project  : env.JOB_NAME,
                stage    : stageName,
                status   : status,
                build    : env.BUILD_NUMBER,
                image    : "${env.DOCKER_REPO}:${imageTag}",
                container: containerName,
                url      : "http://localhost:${hostPort}/",
                timestamp: new Date().format("yyyy-MM-dd'T'HH:mm:ssXXX")
            ]
            def body = groovy.json.JsonOutput.toJson(payload)
            try {
                httpRequest acceptType: 'APPLICATION_JSON',
                            contentType: 'APPLICATION_JSON',
                            httpMode: 'POST',
                            requestBody: body,
                            url: N8N_WEBHOOK_URL,
                            validResponseCodes: '200:299'
                echo "n8n webhook (${status}) sent successfully."
            } catch (err) {
                echo "Failed to send n8n webhook (${status}): ${err}"
            }
        }
    }
}

pipeline {
    // ใช้ agent any เพราะ build จะทำงานบน Jenkins controller (Linux container) อยู่แล้ว
    agent any

    // กัน "เช็คเอาต์ซ้ำซ้อน"
    // ถ้า job เป็นแบบ Pipeline from SCM / Multibranch แนะนำเพิ่ม options { skipDefaultCheckout(true) }
    // เพื่อปิดการ checkout อัตโนมัติก่อนเข้า stages (เพราะเรามี checkout scm อยู่แล้ว)
    options {
        skipDefaultCheckout(true)  // ถ้าเป็น Pipeline from SCM/Multi-branch
        buildDiscarder(logRotator(numToKeepStr: '10')) // เก็บ build ล่าสุด 10 ครั้ง
        disableConcurrentBuilds() // ป้องกันการรันพร้อมกัน
    }

    // กำหนด environment variables
    environment {

        // กำหนดค่า Docker Hub credentials ID ที่ตั้งค่าไว้ใน Jenkins
        DOCKER_HUB_CREDENTIALS_ID = 'dockerhub-cred'
        DOCKER_REPO               = "phakinzaza135/laravel-docker-app"

        // กำหนดค่าสำหรับจำลอง DEV environment บน Local
        DEV_APP_NAME              = "laravel-app-dev"
        DEV_HOST_PORT             = "8001"

        // กำหนดค่าสำหรับจำลอง PROD environment บน Local
        PROD_APP_NAME             = "laravel-app-prod"
        PROD_HOST_PORT            = "8000"
    }

    // กำหนด input parameters สำหรับเลือก Action (Build & Deploy หรือ Rollback)
    // และกำหนดค่า ROLLBACK_TAG กับ ROLLBACK_TARGET เมื่อเลือก Rollback
    parameters {
        choice(
            name: 'ACTION',
            choices: ['Build & Deploy', 'Rollback'],
            description: 'เลือก Action ที่ต้องการทำ'
        )
        string(
            name: 'ROLLBACK_TAG',
            defaultValue: '',
            description: 'ระบุ Image Tag ที่ต้องการ Rollback (เช่น dev-abc1234, main-xyz9876)'
        )
        choice(
            name: 'ROLLBACK_TARGET',
            choices: ['dev', 'prod'],
            description: 'เลือก Environment ที่ต้องการ Rollback'
        )
    }

    // กำหนด stages ของ Pipeline
    stages {

        // =================================================================
        // BUILD STAGES: ทำงานเมื่อ ACTION คือ 'Build & Deploy'
        // =================================================================

        // Stage 1: ดึงโค้ดล่าสุดจาก Git
        // ใช้ checkout scm หากใช้ Pipeline from SCM
        // หรือใช้ git url: 'https://github.com/your-username/your-repo.git'
        stage('Checkout') {
            when { expression { params.ACTION == 'Build & Deploy' } }
            steps {
                echo "🔄 Checking out code..."
                checkout scm
            }
        }

        // Stage 2: Install dependencies และ Run test
        // ใช้ PHP และ Composer Docker image เพื่อความสม่ำเสมอ
        // composer install: ติดตั้ง PHP dependencies
        // php artisan test: รัน Laravel tests
       stage('Install & Test') {
            when { expression { params.ACTION == 'Build & Deploy' } }
            steps {
                script {
                    echo "📦 Installing dependencies and running tests..."
                    withCredentials([string(credentialsId: 'laravel-app-key', variable: 'APP_KEY')]) {
                        docker.image('composer:latest').inside('-u root:root') {
                            // [แก้ไข] จัดลำดับการสร้าง .env และลบคำสั่งที่ไม่จำเป็นออก
                            sh '''
                                set -eux
                                # 1. ติดตั้ง Dependencies ก่อน
                                composer install --prefer-dist --no-interaction --no-progress --optimize-autoloader
                                
                                # 2. สร้างไฟล์ .env จาก .env.example
                                cp .env.example .env
                                
                                # 3. นำ APP_KEY จาก Credentials มาใส่ใน .env
                                # เราไม่จำเป็นต้องใช้ key:generate อีกต่อไป
                                sed -i "s|APP_KEY=.*|APP_KEY=${APP_KEY}|g" .env
                                
                                # 4. ตั้งค่าให้ใช้ SQLite สำหรับการ Test
                                sed -i "s|DB_CONNECTION=.*|DB_CONNECTION=sqlite|g" .env
                                sed -i "s|# DB_DATABASE=|DB_DATABASE=/var/www/html/database/database.sqlite|g" .env
                                touch database/database.sqlite

                                # 5. รันเทส (นำ --parallel ออก)
                                php artisan test
                            '''
                        }
                    }
                }
            }
        }

        // Stage 3: สร้าง Docker Image
        // ใช้ Docker ที่ติดตั้งบน Jenkins agent (ต้องติดตั้ง Docker plugin ก่อน) ใน Jenkins หรือ Docker ใน Docker
         stage('Build & Push Docker Image') {
            when { expression { params.ACTION == 'Build & Deploy' } }
            steps {
                script {
                    def imageTag = "${env.BRANCH_NAME.replaceAll('/', '-')}-${sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()}"
                    env.IMAGE_TAG = imageTag

                    echo "🐳 Building and pushing Docker image: ${DOCKER_REPO}:${env.IMAGE_TAG}"
                    
                    docker.withRegistry('https://index.docker.io/v1/', DOCKER_HUB_CREDENTIALS_ID) {
                        def customImage = docker.build("${DOCKER_REPO}:${env.IMAGE_TAG}", "--target production --no-cache .")
                        customImage.push()
                        
                        if (env.BRANCH_NAME == 'main') {
                            customImage.push('latest')
                        }
                    }
                }
            }
        }

        // =================================================================
        // DEPLOY STAGES: ทำงานเมื่อ ACTION คือ 'Build & Deploy' ตามแต่ละ Branch
        // =================================================================

        // Stage 4: Deploy ไปยังเครื่อง local (Development)
        // ดึง image ล่าสุดจาก Docker Hub มาใช้งาน
        // หยุดและลบ container เก่าที่ชื่อ ${APP_NAME} (ถ้ามี)
        // สร้างและรัน container ใหม่จาก image ล่าสุด
        stage('Deploy to DEV') {
            when {
                allOf {
                    expression { params.ACTION == 'Build & Deploy' }
                    anyOf {
                        branch 'develop'
                        branch 'origin/develop'
                    }
                }
            }
            steps {
                script {
                    echo "🚀 Deploying to DEV environment..."
                    
                    // หยุดและลบ container เก่า
                    sh """
                        docker stop ${DEV_APP_NAME} || true
                        docker rm ${DEV_APP_NAME} || true
                    """
                    
                    // Deploy ด้วย .env จาก Jenkins Credentials
                    withCredentials([
                        file(credentialsId: 'laravel-env-dev', variable: 'ENV_FILE')
                    ]) {
                        sh """
                            docker run -d \
                                --name ${DEV_APP_NAME} \
                                -p ${DEV_HOST_PORT}:80 \
                                --env-file \${ENV_FILE} \
                                ${DOCKER_REPO}:${env.IMAGE_TAG}
                            
                            # รอให้ container เริ่มทำงาน
                            sleep 5
                            
                            # ตรวจสอบสถานะ
                            docker ps | grep ${DEV_APP_NAME} || echo "Container may not be running"
                        """
                    }
                    
                    sendNotificationToN8n('SUCCESS', 'Deploy to DEV', env.IMAGE_TAG, DEV_APP_NAME, DEV_HOST_PORT)
                }
            }
        }

        // Stage 5: รอการอนุมัติ (Approval) ก่อน Deploy ไปยัง Production
        // เงื่อนไข: เมื่อ ACTION คือ 'Build & Deploy' และ branch คือ 'main'
        stage('Approval for Production') {
            when {
                allOf {
                    expression { params.ACTION == 'Build & Deploy' }
                    anyOf {
                        branch 'main'
                        branch 'origin/main'
                    }
                }
            }
            steps {
                script {
                    echo "⏸️  Waiting for approval to deploy to PRODUCTION..."
                    
                    timeout(time: 30, unit: 'MINUTES') {
                        input message: 'Deploy to Production?',
                              ok: 'Deploy',
                              submitter: 'admin'
                    }
                }
            }
        }

        // Stage 6: Deploy ไปยังเครื่อง local (Production)
        // ดึง image ล่าสุดจาก Docker Hub มาใช้งาน
        stage('Deploy to PRODUCTION (Local Docker)') {
            when {
                allOf {
                    expression { params.ACTION == 'Build & Deploy' }
                    anyOf {
                        branch 'main'
                        branch 'origin/main'
                    }
                }
            }
            steps {
                script {
                    echo "🚀 Deploying to PRODUCTION environment..."
                    
                    sh """
                        docker stop ${PROD_APP_NAME} || true
                        docker rm ${PROD_APP_NAME} || true
                    """
                    
                    // Deploy ด้วย .env production จาก Jenkins Credentials
                    withCredentials([
                        file(credentialsId: 'laravel-env-prod', variable: 'ENV_FILE')
                    ]) {
                        sh """
                            docker run -d \
                                --name ${PROD_APP_NAME} \
                                -p ${PROD_HOST_PORT}:80 \
                                --env-file \${ENV_FILE} \
                                --restart unless-stopped \
                                ${DOCKER_REPO}:${env.IMAGE_TAG}
                            
                            sleep 5
                            docker ps | grep ${PROD_APP_NAME} || echo "Container may not be running"
                        """
                    }
                    
                    sendNotificationToN8n('SUCCESS', 'Deploy to PRODUCTION', env.IMAGE_TAG, PROD_APP_NAME, PROD_HOST_PORT)
                }
            }
        }

        // =================================================================
        // ROLLBACK STAGE: ทำงานเมื่อ ACTION คือ 'Rollback'
        // =================================================================
        stage('Execute Rollback') {
            when {
                expression { params.ACTION == 'Rollback' }
            }
            steps {
                script {
                    if (!params.ROLLBACK_TAG) {
                        error("❌ ROLLBACK_TAG is required!")
                    }
                    
                    def targetAppName = params.ROLLBACK_TARGET == 'prod' ? PROD_APP_NAME : DEV_APP_NAME
                    def targetHostPort = params.ROLLBACK_TARGET == 'prod' ? PROD_HOST_PORT : DEV_HOST_PORT
                    def envCredId = params.ROLLBACK_TARGET == 'prod' ? 'laravel-env-prod' : 'laravel-env-dev'
                    
                    echo "⏪ Rolling back ${params.ROLLBACK_TARGET.toUpperCase()} to tag: ${params.ROLLBACK_TAG}"
                    
                    sh """
                        docker stop ${targetAppName} || true
                        docker rm ${targetAppName} || true
                    """
                    
                    withCredentials([
                        file(credentialsId: envCredId, variable: 'ENV_FILE')
                    ]) {
                        sh """
                            docker run -d \
                                --name ${targetAppName} \
                                -p ${targetHostPort}:80 \
                                --env-file \${ENV_FILE} \
                                --restart unless-stopped \
                                ${DOCKER_REPO}:${params.ROLLBACK_TAG}
                            
                            sleep 5
                            docker ps | grep ${targetAppName}
                        """
                    }
                    
                    sendNotificationToN8n('SUCCESS', 'Rollback', params.ROLLBACK_TAG, targetAppName, targetHostPort)
                }
            }
        }
    }

    // กำหนด post actions
    // เช่น การแจ้งเตือนเมื่อ pipeline เสร็จสิ้น
    // สามารถเพิ่มการแจ้งเตือนผ่าน email, Slack, หรืออื่นๆ ได้ตามต้องการ
   post {
        always {
            // ใช้ script block เพื่อให้สามารถใช้เงื่อนไข if ได้
            script {
                if (params.ACTION == 'Build & Deploy') {
                    echo "Cleaning up Docker images on agent..."
                    // ใช้ try-catch เพื่อให้ pipeline ไม่ล้มเหลวหากลบ image ไม่สำเร็จ
                    try {
                        sh """
                            docker image rm -f ${DOCKER_REPO}:${env.IMAGE_TAG} || true
                            docker image rm -f ${DOCKER_REPO}:latest || true
                        """
                    } catch (err) {
                        echo "Could not clean up images, but continuing..."
                    }
                }
                // ส่วนของการลบ Workspace
                echo "Cleaning up workspace..."
                cleanWs()
            }
        }
        failure {
            echo "❌ Pipeline failed!"
            // ส่งข้อมูลไปยัง n8n webhook เมื่อ pipeline ล้มเหลว
            sendNotificationToN8n('failed', "Pipeline Failed", 'N/A', 'N/A', 'N/A')
        }
    }
}
