# .NET REST API Docker Setup Script (PowerShell)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host ".NET REST API Docker Setup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Function to prompt for yes/no
function Prompt-YesNo {
    param(
        [string]$Prompt,
        [string]$Default = "n"
    )
    
    $options = if ($Default -eq "y") { "[Y/n]" } else { "[y/N]" }
    $response = Read-Host "$Prompt $options"
    
    if ([string]::IsNullOrWhiteSpace($response)) {
        $response = $Default
    }
    
    return $response -match '^[Yy]'
}

# Function to prompt for choice
function Prompt-Choice {
    param(
        [string]$Prompt,
        [string[]]$Options
    )
    
    Write-Host $Prompt
    for ($i = 0; $i -lt $Options.Length; $i++) {
        Write-Host "  $($i+1). $($Options[$i])"
    }
    
    while ($true) {
        $choice = Read-Host "Enter choice [1-$($Options.Length)]"
        if ($choice -match '^\d+$' -and [int]$choice -ge 1 -and [int]$choice -le $Options.Length) {
            return $Options[[int]$choice - 1]
        } else {
            Write-Host "Invalid choice. Please enter a number between 1 and $($Options.Length)." -ForegroundColor Red
        }
    }
}

# Database selection
Write-Host "Database Configuration" -ForegroundColor Yellow
$DATABASE = Prompt-Choice "Select database:" @("PostgreSQL", "SQL Server")
Write-Host ""

# Caching configuration
Write-Host "Caching Configuration" -ForegroundColor Yellow
$USE_CACHING = Prompt-YesNo "Enable Redis caching?" "y"
Write-Host ""

# Queuing configuration
Write-Host "Queuing Configuration" -ForegroundColor Yellow
$USE_QUEUING = Prompt-YesNo "Enable message queuing?" "y"
$QUEUE_TYPE = "None"

if ($USE_QUEUING) {
    $QUEUE_TYPE = Prompt-Choice "Select queue provider:" @("Redis", "RabbitMQ")
}
Write-Host ""

# Generate docker-compose override file
$OVERRIDE_FILE = "docker-compose.override.yml"

$overrideContent = @"
version: '3.8'

services:
  api:
    environment:
"@

# Set database configuration
if ($DATABASE -eq "SQL Server") {
    $overrideContent += @"
      - Database__Provider=SqlServer
      - ConnectionStrings__DefaultConnection=Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;
"@
} else {
    $overrideContent += @"
      - Database__Provider=Postgres
      - ConnectionStrings__DefaultConnection=Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres
"@
}

# Set caching configuration
if ($USE_CACHING) {
    $overrideContent += @"
      - ConnectionStrings__Redis=redis:6379
"@
} else {
    $overrideContent += @"
      - ConnectionStrings__Redis=
"@
}

# Set queuing configuration
if ($USE_QUEUING) {
    if ($QUEUE_TYPE -eq "RabbitMQ") {
        $overrideContent += @"
      - Queue__Provider=RabbitMQ
      - ConnectionStrings__RabbitMQ=amqp://admin:admin@rabbitmq:5672/
"@
    } else {
        $overrideContent += @"
      - Queue__Provider=Redis
      - ConnectionStrings__RabbitMQ=
"@
    }
} else {
    $overrideContent += @"
      - Queue__Provider=None
      - ConnectionStrings__RabbitMQ=
"@
}

# Set dependencies
$overrideContent += @"
    depends_on:
"@

if ($DATABASE -eq "SQL Server") {
    $overrideContent += @"
      sqlserver:
        condition: service_healthy
"@
} else {
    $overrideContent += @"
      postgres:
        condition: service_healthy
"@
}

if ($USE_CACHING -or ($USE_QUEUING -and $QUEUE_TYPE -eq "Redis")) {
    $overrideContent += @"
      redis:
        condition: service_healthy
"@
}

if ($USE_QUEUING -and $QUEUE_TYPE -eq "RabbitMQ") {
    $overrideContent += @"
      rabbitmq:
        condition: service_healthy
"@
}

$overrideContent | Out-File -FilePath $OVERRIDE_FILE -Encoding utf8

# Generate appsettings override
$APP_SETTINGS_FILE = "appsettings.generated.json"

$appSettingsContent = @{
    Database = @{
        Provider = $DATABASE
    }
    ConnectionStrings = @{}
    Queue = @{
        Provider = if ($USE_QUEUING) { $QUEUE_TYPE } else { "None" }
    }
}

if ($DATABASE -eq "SQL Server") {
    $appSettingsContent.ConnectionStrings.DefaultConnection = "Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;"
} else {
    $appSettingsContent.ConnectionStrings.DefaultConnection = "Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres"
}

if ($USE_CACHING) {
    $appSettingsContent.ConnectionStrings.Redis = "redis:6379"
} else {
    $appSettingsContent.ConnectionStrings.Redis = ""
}

if ($USE_QUEUING -and $QUEUE_TYPE -eq "RabbitMQ") {
    $appSettingsContent.ConnectionStrings.RabbitMQ = "amqp://admin:admin@rabbitmq:5672/"
} else {
    $appSettingsContent.ConnectionStrings.RabbitMQ = ""
}

$appSettingsContent | ConvertTo-Json -Depth 10 | Out-File -FilePath $APP_SETTINGS_FILE -Encoding utf8

# Summary
Write-Host "========================================" -ForegroundColor Green
Write-Host "Configuration Summary" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Database:        " -NoNewline
Write-Host $DATABASE -ForegroundColor Cyan
Write-Host "Caching:         " -NoNewline
Write-Host $(if ($USE_CACHING) { "Enabled (Redis)" } else { "Disabled" }) -ForegroundColor Cyan
Write-Host "Queuing:         " -NoNewline
Write-Host $(if ($USE_QUEUING) { "Enabled ($QUEUE_TYPE)" } else { "Disabled" }) -ForegroundColor Cyan
Write-Host ""
Write-Host "Generated files:" -ForegroundColor Green
Write-Host "  - $OVERRIDE_FILE" -ForegroundColor Yellow
Write-Host "  - $APP_SETTINGS_FILE" -ForegroundColor Yellow
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Green
Write-Host "  1. Review the generated configuration files"
Write-Host "  2. Run: " -NoNewline
Write-Host "docker-compose up -d" -ForegroundColor Cyan
Write-Host "  3. Access API at: " -NoNewline
Write-Host "http://localhost:8080/swagger" -ForegroundColor Cyan
Write-Host ""
