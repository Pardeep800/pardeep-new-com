#!/bin/bash

# Green AI - Individual Service Startup Script
# This script starts services one by one to avoid build cache issues

set -e

echo "🚀 Starting Green AI services individually..."

# Function to check if service is running
check_service() {
    local service_name=$1
    local port=$2
    echo "Checking if $service_name is running on port $port..."
    if curl -s "http://localhost:$port/health" >/dev/null 2>&1; then
        echo "✅ $service_name is already running"
        return 0
    else
        echo "❌ $service_name is not running"
        return 1
    fi
}

# Function to wait for service to be ready
wait_for_service() {
    local service_name=$1
    local port=$2
    local max_attempts=30
    local attempt=1
    
    echo "⏳ Waiting for $service_name to be ready..."
    while [ $attempt -le $max_attempts ]; do
        if curl -s "http://localhost:$port/health" >/dev/null 2>&1; then
            echo "✅ $service_name is ready!"
            return 0
        fi
        echo "Attempt $attempt/$max_attempts - $service_name not ready yet..."
        sleep 2
        attempt=$((attempt + 1))
    done
    
    echo "❌ $service_name failed to start within timeout"
    return 1
}

# Start services in dependency order
echo ""
echo "1. Starting Redis database..."
if ! check_service "Redis" "6379"; then
    make start-redis
    sleep 5
fi

echo ""
echo "2. Starting Config Service..."
if ! check_service "Config Service" "3008"; then
    make start-config
    wait_for_service "Config Service" "3008"
fi

echo ""
echo "3. Starting Auth Service..."
if ! check_service "Auth Service" "3001"; then
    make start-auth
    wait_for_service "Auth Service" "3001"
fi

echo ""
echo "4. Starting Audit Service..."
if ! check_service "Audit Service" "3007"; then
    make start-audit
    wait_for_service "Audit Service" "3007"
fi

echo ""
echo "5. Starting Project Service..."
if ! check_service "Project Service" "3003"; then
    make start-project
    wait_for_service "Project Service" "3003"
fi

echo ""
echo "6. Starting Document Service..."
if ! check_service "Document Service" "3004"; then
    make start-document
    wait_for_service "Document Service" "3004"
fi

echo ""
echo "7. Starting OCR Service..."
if ! check_service "OCR Service" "3006"; then
    make start-ocr
    wait_for_service "OCR Service" "3006"
fi

echo ""
echo "8. Starting Notification Service..."
if ! check_service "Notification Service" "3005"; then
    make start-notification
    wait_for_service "Notification Service" "3005"
fi

echo ""
echo "9. Starting API Gateway..."
if ! check_service "API Gateway" "3000"; then
    make start-api-gateway
    wait_for_service "API Gateway" "3000"
fi

echo ""
echo "🎉 All services started successfully!"
echo ""
echo "Service Status:"
make health

echo ""
echo "📋 Available commands:"
echo "  make logs                    - View all service logs"
echo "  make logs-service SERVICE=name - View specific service logs"
echo "  make health                  - Check service health"
echo "  make stop                    - Stop all services"
echo "  make docker-restart-service SERVICE=name - Restart specific service"