# .NET REST API Docker Template

A dockerized .NET 8 REST API template with Redis, PostgreSQL/SQL Server, and queuing capabilities.

## Features

- **.NET 8 Web API** - Modern REST API framework
- **Redis** - Caching and optional message queuing
- **RabbitMQ** - Enterprise message queuing (alternative to Redis)
- **PostgreSQL** - Primary database (default)
- **SQL Server** - Alternative database option
- **Docker Compose** - Complete containerized setup
- **Swagger/OpenAPI** - API documentation
- **Serilog** - Structured logging

## Prerequisites

- Docker Desktop (or Docker Engine + Docker Compose)
- .NET 8 SDK (for local development)

## Quick Start

### Using Docker Compose (Recommended)

1. Clone or download this template
2. Run the entire stack:
```bash
docker-compose up -d
```

3. Access the API:
   - API: http://localhost:8080
   - Swagger UI: http://localhost:8080/swagger
   - PostgreSQL: localhost:5432
   - SQL Server: localhost:1433
   - Redis: localhost:6379
   - RabbitMQ Management UI: http://localhost:15672 (admin/admin)

### Interactive Setup Script (Recommended)

Use the interactive setup script to configure your application:

**Linux/Mac:**
```bash
./setup.sh
```

**Windows (PowerShell):**
```powershell
.\setup.ps1
```

The script will prompt you to:
- Choose database (PostgreSQL or SQL Server)
- Enable/disable Redis caching
- Enable/disable message queuing
- Select queue provider (Redis or RabbitMQ) if queuing is enabled

The script generates:
- `docker-compose.override.yml` - Docker configuration override
- `appsettings.generated.json` - Application settings reference

After running the script:
```bash
docker-compose up -d
```

### Local Development

1. Start dependencies:
```bash
docker-compose up -d postgres redis rabbitmq
```

2. Run the API:
```bash
dotnet run
```

## Configuration

### Database Selection

Edit `appsettings.json` or set environment variables:

```json
{
  "Database": {
    "Provider": "Postgres"  // or "SqlServer"
  }
}
```

### Connection Strings

**PostgreSQL:**
```
Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres
```

**SQL Server:**
```
Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;
```

**Redis:**
```
redis:6379
```

**RabbitMQ:**
```
amqp://admin:admin@rabbitmq:5672/
```

### Environment Variables

You can override settings using environment variables in `docker-compose.yml`:

```yaml
environment:
  - Database__Provider=Postgres
  - Queue__Provider=Redis  # or "RabbitMQ"
  - ConnectionStrings__DefaultConnection=Host=postgres;...
  - ConnectionStrings__Redis=redis:6379
  - ConnectionStrings__RabbitMQ=amqp://admin:admin@rabbitmq:5672/
```

## API Endpoints

- `GET /api/taskitems` - Get all task items
- `GET /api/taskitems/{id}` - Get a specific task item
- `POST /api/taskitems` - Create a new task item
- `PUT /api/taskitems/{id}` - Update a task item
- `DELETE /api/taskitems/{id}` - Delete a task item
- `GET /api/taskitems/queue/stats` - Get queue statistics

## Architecture

### Services

- **ICacheService** - Redis-based caching
- **IQueueService** - Redis or RabbitMQ-based message queuing (configurable)
- **ApplicationDbContext** - Entity Framework Core context

### Features Demonstrated

1. **Caching**: Task items are cached in Redis for 5 minutes
2. **Queuing**: Task operations are queued for async processing (Redis or RabbitMQ)
3. **Database**: Supports both PostgreSQL and SQL Server

## Switching Between Databases

### Use PostgreSQL (Default)
```yaml
environment:
  - Database__Provider=Postgres
  - ConnectionStrings__DefaultConnection=Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres
```

### Use SQL Server
```yaml
environment:
  - Database__Provider=SqlServer
  - ConnectionStrings__DefaultConnection=Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;
```

Update `docker-compose.yml` to use the appropriate database service dependency.

## Switching Between Queue Providers

### Use Redis (Default)
```yaml
environment:
  - Queue__Provider=Redis
  - ConnectionStrings__Redis=redis:6379
```

Or use the compose file:
```bash
docker-compose up -d
```

### Use RabbitMQ
```yaml
environment:
  - Queue__Provider=RabbitMQ
  - ConnectionStrings__RabbitMQ=amqp://admin:admin@rabbitmq:5672/
```

Or use the compose override:
```bash
docker-compose -f docker-compose.yml -f docker-compose.rabbitmq.yml up -d
```

Access RabbitMQ Management UI at http://localhost:15672 (admin/admin)

## Building

```bash
docker-compose build
```

## Stopping Services

```bash
docker-compose down
```

To remove volumes (data):
```bash
docker-compose down -v
```

## Project Structure

```
.
├── Controllers/          # API controllers
├── Data/                # Database context
├── Models/              # Data models
├── Services/            # Business logic services
├── Program.cs           # Application entry point
├── appsettings.json     # Configuration
├── Dockerfile           # Container definition
└── docker-compose.yml   # Multi-container setup
```

## License

MIT
