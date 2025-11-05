# Laravel Docker App

Laravel application with Docker containerization for development and production.

## 📦 Files Created

- **Dockerfile** - Multi-stage build (builder + production)
- **docker-compose.dev.yml** - Development environment with MySQL
- **.dockerignore** - Files to exclude from Docker build
- **docker/nginx/default.conf** - Nginx configuration

## 🚀 Quick Start

### Development Mode

```bash
# 1. Copy environment file
cp .env.example .env

# 2. Generate application key (if not exists)
php artisan key:generate

# 3. Start development containers
docker-compose -f docker-compose.dev.yml up -d

# 4. Install dependencies (first time only)
docker exec laravel-app-dev-instance composer install
docker exec laravel-app-dev-instance npm install

# 5. Run migrations
docker exec laravel-app-dev-instance php artisan migrate

# 6. Access application
# http://localhost:8001
```

### Production Build

```bash
# Build production image
docker build -t laravel-app:latest --target production .

# Run production container
docker run -d \
  -p 8000:80 \
  --name laravel-app \
  -e APP_KEY=your-app-key \
  -e DB_HOST=your-db-host \
  -e DB_DATABASE=your-database \
  -e DB_USERNAME=your-username \
  -e DB_PASSWORD=your-password \
  laravel-app:latest
```

## 📋 Docker Compose Services

### app-dev (Laravel Application)
- **Port**: 8001 (host) → 8000 (container)
- **Command**: `php artisan serve`
- **Hot Reload**: ✅ (Volume mounted)

### mysql (Database)
- **Port**: 3307 (host) → 3306 (container)
- **Database**: laravel
- **User**: laravel
- **Password**: secret
- **Root Password**: root

## 🛠️ Useful Commands

```bash
# View logs
docker-compose -f docker-compose.dev.yml logs -f

# Access container shell
docker exec -it laravel-app-dev-instance sh

# Run artisan commands
docker exec laravel-app-dev-instance php artisan migrate
docker exec laravel-app-dev-instance php artisan db:seed
docker exec laravel-app-dev-instance php artisan cache:clear

# Run composer commands
docker exec laravel-app-dev-instance composer install
docker exec laravel-app-dev-instance composer update

# Run npm commands
docker exec laravel-app-dev-instance npm install
docker exec laravel-app-dev-instance npm run dev
docker exec laravel-app-dev-instance npm run build

# Stop containers
docker-compose -f docker-compose.dev.yml down

# Stop and remove volumes
docker-compose -f docker-compose.dev.yml down -v
```

## 🏗️ Architecture

### Multi-Stage Dockerfile

**Builder Stage** (Development):
- PHP 8.2 FPM Alpine
- All PHP extensions
- Composer & NPM
- Development dependencies

**Production Stage**:
- Nginx Alpine + PHP-FPM
- Optimized for production
- No development dependencies
- Minimal image size

## 📁 Volume Mappings (Development)

```yaml
volumes:
  - ./:/var/www/html                    # Source code
  - /var/www/html/vendor                # Exclude vendor
  - /var/www/html/node_modules          # Exclude node_modules
  - /var/www/html/storage/framework/*   # Exclude cache/sessions/views
```

## 🔐 Environment Variables

Required for production:

```env
APP_KEY=base64:...
APP_ENV=production
APP_DEBUG=false
DB_HOST=your-database-host
DB_DATABASE=your-database-name
DB_USERNAME=your-username
DB_PASSWORD=your-password
```

## 🧪 Testing

```bash
# Run PHPUnit tests
docker exec laravel-app-dev-instance php artisan test

# Run specific test file
docker exec laravel-app-dev-instance php artisan test --filter=ExampleTest
```

## 📊 Image Sizes

- **Builder stage**: ~400MB (includes all dev tools)
- **Production stage**: ~50-80MB (optimized)

## ✅ Features

- ✨ Multi-stage build
- ✨ Hot reload in development
- ✨ MySQL database included
- ✨ Nginx + PHP-FPM in production
- ✨ Optimized layer caching
- ✨ Health checks
- ✨ Volume exclusions for better performance

## 🔧 Troubleshooting

### Permission Issues
```bash
# Fix storage permissions
docker exec laravel-app-dev-instance chmod -R 775 storage bootstrap/cache
docker exec laravel-app-dev-instance chown -R www-data:www-data storage bootstrap/cache
```

### Clear All Caches
```bash
docker exec laravel-app-dev-instance php artisan cache:clear
docker exec laravel-app-dev-instance php artisan config:clear
docker exec laravel-app-dev-instance php artisan route:clear
docker exec laravel-app-dev-instance php artisan view:clear
```

### Database Connection Issues
```bash
# Check MySQL is ready
docker-compose -f docker-compose.dev.yml ps

# View MySQL logs
docker logs laravel-mysql-dev
```

## 📝 Notes

- Make sure `APP_KEY` is set in `.env`
- Run migrations after first setup
- Use `php artisan key:generate` to generate new key
- Production requires proper database configuration
