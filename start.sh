#!/bin/bash

echo "🚀 Green AI Monorepo Startup Script"
echo "=================================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# Check if Docker is running
echo "🔍 Checking prerequisites..."

if ! docker info > /dev/null 2>&1; then
    print_error "Docker is not running!"
    print_info "Please start Docker Desktop and try again."
    print_info "On macOS: Open Docker Desktop application"
    print_info "On Linux: sudo systemctl start docker"
    print_info "On Windows: Start Docker Desktop"
    exit 1
fi

print_status "Docker is running"

# Check if Docker Compose is available
if ! command -v docker-compose &> /dev/null; then
    print_error "Docker Compose is not installed!"
    print_info "Please install Docker Compose: https://docs.docker.com/compose/install/"
    exit 1
fi

print_status "Docker Compose is available"

# Check for pnpm, install if not available
if ! command -v pnpm &> /dev/null; then
    print_warning "pnpm is not installed. Installing..."
    npm install -g pnpm
    if [ $? -eq 0 ]; then
        print_status "pnpm installed successfully"
    else
        print_error "Failed to install pnpm"
        exit 1
    fi
else
    print_status "pnpm is available"
fi

# Install dependencies
echo ""
echo "📦 Installing dependencies..."
pnpm install

if [ $? -ne 0 ]; then
    print_error "Failed to install dependencies"
    exit 1
fi

print_status "Dependencies installed"

# Build Docker images
echo ""
echo "🔧 Building Docker images..."
docker-compose build

if [ $? -ne 0 ]; then
    print_error "Failed to build Docker images"
    exit 1
fi

print_status "Docker images built successfully"

# Start services
echo ""
echo "🎯 Starting services..."
docker-compose up -d

if [ $? -ne 0 ]; then
    print_error "Failed to start services"
    exit 1
fi

print_status "Services started"

# Wait for services to be ready
echo ""
echo "⏳ Waiting for services to be ready..."
sleep 15

# Check service health
echo ""
echo "🏥 Checking service health..."

declare -a services=(
    "api-gateway:3000"
    "auth-service:3001" 
)

all_healthy=true

for service in "${services[@]}"; do
    IFS=':' read -r name port <<< "$service"
    if curl -f http://localhost:$port/health > /dev/null 2>&1; then
        print_status "$name is healthy"
    else
        print_error "$name is not responding"
        all_healthy=false
    fi
done

echo ""
if [ "$all_healthy" = true ]; then
    print_status "All core services are running successfully!"
    echo ""
    echo "📍 Service URLs:"
    echo "   🌐 API Gateway: http://localhost:3000"
    echo "   🔐 Auth Service: http://localhost:3001"  
    echo ""
    echo "📍 Database URLs:"
    echo "   🍃 MongoDB: mongodb://admin:password123@localhost:27017/leed_ai?authSource=admin"
    echo "   ⚡ Redis: redis://:redis123@localhost:6379"
    echo ""
    echo "🔧 Useful commands:"
    echo "   📋 View logs: make logs"
    echo "   🛑 Stop services: make stop"  
    echo "   🔄 Restart services: make restart"
    echo "   ❤️  Check health: make health"
    echo ""
    print_status "Setup complete! Your Green AI services are ready to use."
else
    print_warning "Some services are not healthy yet."
    print_info "This is normal - services may take a few more minutes to fully start."
    print_info "Run 'make health' in a few minutes to check again."
    print_info "View logs with: make logs"
fi