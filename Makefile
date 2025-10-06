# LEED-AI Monorepo Makefile

.PHONY: help install start dev build test clean docker-build docker-up docker-down logs

install: ## Install dependencies for all services
	@echo "Installing dependencies with pnpm..."
	@command -v pnpm >/dev/null 2>&1 || { echo "❌ pnpm is not installed. Installing pnpm..."; npm install -g pnpm; }
	pnpm install

start: ## Start all services in production mode with Docker
	docker-compose up -d
	@echo "✅ Services started! Use 'make logs' to view logs or 'make health' to check status"

dev: ## Start all services in development mode with Docker
	docker-compose up -d
	@echo "✅ Development environment started!"

dev-local: ## Start all services locally (without Docker)
	npm run dev

dev-docker: ## Start development environment with Docker (alias for dev)
	make dev

build: ## Build all services
	npm run build

test: ## Run tests for all services
	npm run test

lint: ## Run linting for all services
	npm run lint

clean: ## Clean build artifacts and Docker resources
	npm run clean
	docker system prune -f

clean-docker: ## Clean Docker build cache and node_modules to resolve permission issues
	@echo "🧹 Cleaning Docker build cache and node_modules..."
	@docker-compose down
	@docker system prune -a --volumes -f
	@find packages -name "node_modules" -type d -exec rm -rf {} + 2>/dev/null || true
	@find services -name "node_modules" -type d -exec rm -rf {} + 2>/dev/null || true
	@rm -rf node_modules
	@pnpm store prune
	@pnpm install
	@echo "✅ Cleanup completed! You can now run docker-compose up --build"

clean-logs: ## Clean Docker logs and service log files
	@echo "🧹 Cleaning Docker logs and service log files..."
	@docker-compose down
	@docker system prune -f
	@find . -name "*.log" -type f -exec rm -f {} +
	@find services/*/logs -name "*.log" -type f -exec rm -f {} + 2>/dev/null || true
	@find packages/*/logs -name "*.log" -type f -exec rm -f {} + 2>/dev/null || true
	@find services/*/logs -name "*-audit.json" -type f -exec rm -f {} + 2>/dev/null || true
	@rm -rf services/document-service/logs/*.log 2>/dev/null || true
	@rm -rf services/document-service/logs/*-audit.json 2>/dev/null || true
	@rm -rf services/auth-service/logs/*.log 2>/dev/null || true
	@rm -rf services/auth-service/logs/*-audit.json 2>/dev/null || true
	@rm -rf services/project-service/logs/*.log 2>/dev/null || true
	@rm -rf services/project-service/logs/*-audit.json 2>/dev/null || true
	@rm -rf services/notification-service/logs/*.log 2>/dev/null || true
	@rm -rf services/notification-service/logs/*-audit.json 2>/dev/null || true
	@rm -rf services/audit-service/logs/*.log 2>/dev/null || true
	@rm -rf services/audit-service/logs/*-audit.json 2>/dev/null || true
	@rm -rf services/config-service/logs/*.log 2>/dev/null || true
	@rm -rf services/config-service/logs/*-audit.json 2>/dev/null || true
	@echo "✅ All logs cleaned!"

# Docker commands
docker-build: ## Build Docker images for all services
	docker-compose build

docker-up: ## Start all services with Docker
	docker-compose up -d

docker-down: ## Stop all Docker services
	docker-compose down

docker-restart: ## Restart all Docker services
	docker-compose restart

docker-restart-service: ## Restart a specific Docker service (usage: make docker-restart-service SERVICE=auth-service)
	docker-compose restart $(SERVICE)

docker-rebuild: ## Rebuild and restart Docker services
	docker-compose down
	docker-compose build --no-cache
	docker-compose up -d

# Service management
stop: ## Stop all services
	docker-compose down

stop-service: ## Stop a specific service (usage: make stop-service SERVICE=auth-service)
	docker-compose stop $(SERVICE)

restart: ## Restart all services
	make stop
	make start

# Database commands
db-seed: ## Seed the database with initial data
	npm run db:seed

db-reset: ## Reset database (WARNING: This will delete all data)
	docker-compose down -v
	docker volume rm $$(docker volume ls -q | grep leed) 2>/dev/null || true
	make start

# Monitoring commands
logs: ## Show logs from all Docker services
	docker-compose logs -f

logs-service: ## Show logs for specific service (usage: make logs-service SERVICE=auth-service)
	docker-compose logs -f $(SERVICE)

status: ## Show status of all services
	docker-compose ps

# Development utilities
reset: ## Reset development environment
	make docker-down
	docker volume rm $$(docker volume ls -q | grep leed) 2>/dev/null || true
	make docker-up

health: ## Check health of all services
	@echo "Checking service health..."
	@curl -s http://localhost:3000/health >/dev/null 2>&1 && echo "✅ API Gateway: UP" || echo "❌ API Gateway: DOWN"
	@curl -s http://localhost:3001/health >/dev/null 2>&1 && echo "✅ Auth Service: UP" || echo "❌ Auth Service: DOWN"
	@curl -s http://localhost:3003/health >/dev/null 2>&1 && echo "✅ Project Service: UP" || echo "❌ Project Service: DOWN"
	@curl -s http://localhost:3004/health >/dev/null 2>&1 && echo "✅ Document Service: UP" || echo "❌ Document Service: DOWN"
	@curl -s http://localhost:3005/health >/dev/null 2>&1 && echo "✅ Notification Service: UP" || echo "❌ Notification Service: DOWN"
	@curl -s http://localhost:3006/health >/dev/null 2>&1 && echo "✅ OCR Service: UP" || echo "❌ OCR Service: DOWN"
	@curl -s http://localhost:3007/health >/dev/null 2>&1 && echo "✅ Audit Service: UP" || echo "❌ Audit Service: DOWN"
	@curl -s http://localhost:3008/health >/dev/null 2>&1 && echo "✅ Config Service: UP" || echo "❌ Config Service: DOWN"

# Database health check
db-health: ## Check database health
	@echo "Checking database health..."
	@docker exec leed-redis redis-cli -a ${REDIS_PASSWORD} ping >/dev/null 2>&1 && echo "✅ Redis: UP" || echo "❌ Redis: DOWN"
	@echo "✅ MongoDB Atlas: Using remote database"

setup: ## Complete setup: install dependencies and build images
	@echo "🔧 Setting up Green AI Monorepo..."
	@command -v pnpm >/dev/null 2>&1 || { echo "❌ pnpm is not installed. Installing pnpm..."; npm install -g pnpm; }
	make setup-env
	pnpm install
	docker-compose build
	@echo "✅ Setup complete! Run 'make start' to launch services."

quick-start: ## Complete setup and start services
	@chmod +x start.sh
	@./start.sh

# Production commands
deploy-staging: ## Deploy to staging environment
	docker-compose -f docker/prod/docker-compose.staging.yml up -d

deploy-prod: ## Deploy to production environment
	docker-compose -f docker/prod/docker-compose.prod.yml up -d

# Utility commands
shell-mongo: ## Open MongoDB shell
	docker exec -it leed-mongodb mongosh "mongodb://admin:password123@localhost:27017/leed_ai?authSource=admin"

shell-redis: ## Open Redis CLI
	docker exec -it leed-redis redis-cli -a ${REDIS_PASSWORD}

backup-db: ## Backup MongoDB database
	@mkdir -p backups
	docker exec leed-mongodb mongodump --uri="mongodb://admin:password123@localhost:27017/leed_ai?authSource=admin" --out=/tmp/backup
	docker cp leed-mongodb:/tmp/backup ./backups/mongodb-backup-$$(date +%Y%m%d-%H%M%S)
	@echo "✅ Database backup completed in ./backups/"

dev-watch: ## Start services with hot reload enabled
	docker-compose up --build

dev-rebuild: ## Rebuild and start with hot reload
	docker-compose down
	docker-compose build --no-cache
	docker-compose up

dev-logs: ## Follow logs in development mode
	docker-compose logs -f

setup-env: ## Setup .env file from example
	@if [ ! -f .env ]; then \
		cp .env.example .env; \
		echo "✅ .env file created from .env.example"; \
		echo "⚠️  Please update the .env file with your actual values"; \
	else \
		echo "✅ .env file already exists"; \
	fi

# Service-specific commands
start-api-gateway: ## Start only API Gateway
	docker-compose up -d api-gateway
start-auth: ## Start only Auth Service
	docker-compose up -d auth-service
start-redis: ## Start only databases ( Redis)
	docker-compose up -d redis
start-audit: ## Start only Audit Service
	docker-compose up -d audit-service
start-notification: ## Start only Notification Service
	docker-compose up -d notification-service
start-project: ## Start only Project Service
	docker-compose up -d project-service
start-document: ## Start only Document Service
	docker-compose up -d document-service
start-config: ## Start only Config Service
	docker-compose up -d config-service
start-ocr: ## Start only OCR Service
	docker-compose up -d ocr-service

# Individual service startup with dependency management
start-dev: ## Start services individually with dependency order
	@chmod +x start-services-individually.sh
	@./start-services-individually.sh