#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}.NET REST API Docker Setup Script${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Function to prompt for yes/no
prompt_yes_no() {
    local prompt="$1"
    local default="$2"
    local result
    
    if [ "$default" = "y" ]; then
        read -p "$prompt [Y/n]: " result
        result=${result:-y}
    else
        read -p "$prompt [y/N]: " result
        result=${result:-n}
    fi
    
    case "$result" in
        [Yy]*) echo "yes" ;;
        *) echo "no" ;;
    esac
}

# Function to prompt for choice
prompt_choice() {
    local prompt="$1"
    shift
    local options=("$@")
    local choice
    
    echo "$prompt"
    for i in "${!options[@]}"; do
        echo "  $((i+1)). ${options[i]}"
    done
    
    while true; do
        read -p "Enter choice [1-${#options[@]}]: " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#options[@]}" ]; then
            echo "${options[$((choice-1))]}"
            break
        else
            echo -e "${RED}Invalid choice. Please enter a number between 1 and ${#options[@]}.${NC}"
        fi
    done
}

# Database selection
echo -e "${YELLOW}Database Configuration${NC}"
DATABASE=$(prompt_choice "Select database:" "PostgreSQL" "SQL Server")
echo ""

# Caching configuration
echo -e "${YELLOW}Caching Configuration${NC}"
USE_CACHING=$(prompt_yes_no "Enable Redis caching?" "y")
echo ""

# Queuing configuration
echo -e "${YELLOW}Queuing Configuration${NC}"
USE_QUEUING=$(prompt_yes_no "Enable message queuing?" "y")
QUEUE_TYPE="None"

if [ "$USE_QUEUING" = "yes" ]; then
    QUEUE_TYPE=$(prompt_choice "Select queue provider:" "Redis" "RabbitMQ")
fi
echo ""

# Generate docker-compose override file
OVERRIDE_FILE="docker-compose.override.yml"

cat > "$OVERRIDE_FILE" << EOF
version: '3.8'

services:
  api:
    environment:
EOF

# Set database configuration
if [ "$DATABASE" = "SQL Server" ]; then
    echo "      - Database__Provider=SqlServer" >> "$OVERRIDE_FILE"
    echo "      - ConnectionStrings__DefaultConnection=Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;" >> "$OVERRIDE_FILE"
else
    echo "      - Database__Provider=Postgres" >> "$OVERRIDE_FILE"
    echo "      - ConnectionStrings__DefaultConnection=Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres" >> "$OVERRIDE_FILE"
fi

# Set caching configuration
if [ "$USE_CACHING" = "yes" ]; then
    echo "      - ConnectionStrings__Redis=redis:6379" >> "$OVERRIDE_FILE"
else
    echo "      - ConnectionStrings__Redis=" >> "$OVERRIDE_FILE"
fi

# Set queuing configuration
if [ "$USE_QUEUING" = "yes" ]; then
    if [ "$QUEUE_TYPE" = "RabbitMQ" ]; then
        echo "      - Queue__Provider=RabbitMQ" >> "$OVERRIDE_FILE"
        echo "      - ConnectionStrings__RabbitMQ=amqp://admin:admin@rabbitmq:5672/" >> "$OVERRIDE_FILE"
    else
        echo "      - Queue__Provider=Redis" >> "$OVERRIDE_FILE"
        echo "      - ConnectionStrings__RabbitMQ=" >> "$OVERRIDE_FILE"
    fi
else
    echo "      - Queue__Provider=None" >> "$OVERRIDE_FILE"
    echo "      - ConnectionStrings__RabbitMQ=" >> "$OVERRIDE_FILE"
fi

# Set dependencies
echo "    depends_on:" >> "$OVERRIDE_FILE"

if [ "$DATABASE" = "SQL Server" ]; then
    echo "      sqlserver:" >> "$OVERRIDE_FILE"
    echo "        condition: service_healthy" >> "$OVERRIDE_FILE"
else
    echo "      postgres:" >> "$OVERRIDE_FILE"
    echo "        condition: service_healthy" >> "$OVERRIDE_FILE"
fi

if [ "$USE_CACHING" = "yes" ] || [ "$USE_QUEUING" = "yes" ] && [ "$QUEUE_TYPE" = "Redis" ]; then
    echo "      redis:" >> "$OVERRIDE_FILE"
    echo "        condition: service_healthy" >> "$OVERRIDE_FILE"
fi

if [ "$USE_QUEUING" = "yes" ] && [ "$QUEUE_TYPE" = "RabbitMQ" ]; then
    echo "      rabbitmq:" >> "$OVERRIDE_FILE"
    echo "        condition: service_healthy" >> "$OVERRIDE_FILE"
fi

# Generate appsettings override
APP_SETTINGS_FILE="appsettings.generated.json"

cat > "$APP_SETTINGS_FILE" << EOF
{
  "Database": {
    "Provider": "$DATABASE"
  },
  "ConnectionStrings": {
EOF

if [ "$DATABASE" = "SQL Server" ]; then
    echo "    \"DefaultConnection\": \"Server=sqlserver,1433;Database=netrestapi;User Id=sa;Password=YourStrong@Passw0rd;TrustServerCertificate=True;\"," >> "$APP_SETTINGS_FILE"
else
    echo "    \"DefaultConnection\": \"Host=postgres;Port=5432;Database=netrestapi;Username=postgres;Password=postgres\"," >> "$APP_SETTINGS_FILE"
fi

if [ "$USE_CACHING" = "yes" ]; then
    echo "    \"Redis\": \"redis:6379\"," >> "$APP_SETTINGS_FILE"
else
    echo "    \"Redis\": \"\"," >> "$APP_SETTINGS_FILE"
fi

if [ "$USE_QUEUING" = "yes" ] && [ "$QUEUE_TYPE" = "RabbitMQ" ]; then
    echo "    \"RabbitMQ\": \"amqp://admin:admin@rabbitmq:5672/\"" >> "$APP_SETTINGS_FILE"
else
    echo "    \"RabbitMQ\": \"\"" >> "$APP_SETTINGS_FILE"
fi

cat >> "$APP_SETTINGS_FILE" << EOF
  },
  "Queue": {
    "Provider": "$([ "$USE_QUEUING" = "yes" ] && echo "$QUEUE_TYPE" || echo "None")"
  }
}
EOF

# Summary
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Configuration Summary${NC}"
echo -e "${GREEN}========================================${NC}"
echo -e "Database:        ${BLUE}$DATABASE${NC}"
echo -e "Caching:         ${BLUE}$([ "$USE_CACHING" = "yes" ] && echo "Enabled (Redis)" || echo "Disabled")${NC}"
echo -e "Queuing:         ${BLUE}$([ "$USE_QUEUING" = "yes" ] && echo "Enabled ($QUEUE_TYPE)" || echo "Disabled")${NC}"
echo ""
echo -e "${GREEN}Generated files:${NC}"
echo -e "  - ${YELLOW}$OVERRIDE_FILE${NC}"
echo -e "  - ${YELLOW}$APP_SETTINGS_FILE${NC}"
echo ""
echo -e "${GREEN}Next steps:${NC}"
echo -e "  1. Review the generated configuration files"
echo -e "  2. Run: ${BLUE}docker-compose up -d${NC}"
echo -e "  3. Access API at: ${BLUE}http://localhost:8080/swagger${NC}"
echo ""
