using Microsoft.EntityFrameworkCore;
using NetRestApiTemplate.Data;
using NetRestApiTemplate.Services;
using Serilog;
using StackExchange.Redis;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// Configure Redis
var redisConnectionString = builder.Configuration.GetConnectionString("Redis");
if (!string.IsNullOrEmpty(redisConnectionString))
{
    builder.Services.AddSingleton<IConnectionMultiplexer>(sp =>
        ConnectionMultiplexer.Connect(redisConnectionString));
    
    // Add Redis caching
    builder.Services.AddStackExchangeRedisCache(options =>
    {
        options.Configuration = redisConnectionString;
    });
}

// Configure Database (Postgres or SQL Server)
var dbProvider = builder.Configuration["Database:Provider"]?.ToLower() ?? "postgres";
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");

if (dbProvider == "postgres" && !string.IsNullOrEmpty(connectionString))
{
    builder.Services.AddDbContext<ApplicationDbContext>(options =>
        options.UseNpgsql(connectionString));
}
else if (dbProvider == "sqlserver" && !string.IsNullOrEmpty(connectionString))
{
    builder.Services.AddDbContext<ApplicationDbContext>(options =>
        options.UseSqlServer(connectionString));
}

// Register services
// Configure Cache Service (Redis or Null if disabled)
var redisConnectionString = builder.Configuration.GetConnectionString("Redis");
if (!string.IsNullOrEmpty(redisConnectionString))
{
    builder.Services.AddScoped<ICacheService, RedisCacheService>();
}
else
{
    builder.Services.AddScoped<ICacheService, NullCacheService>();
}

// Configure Queue Service (Redis, RabbitMQ, or Null if disabled)
var queueProvider = builder.Configuration["Queue:Provider"]?.ToLower() ?? "redis";
var rabbitMQConnectionString = builder.Configuration.GetConnectionString("RabbitMQ");

if (queueProvider == "none" || string.IsNullOrWhiteSpace(queueProvider))
{
    // Queuing disabled
    builder.Services.AddScoped<IQueueService, NullQueueService>();
}
else if (queueProvider == "rabbitmq" && !string.IsNullOrEmpty(rabbitMQConnectionString))
{
    builder.Services.AddSingleton<IQueueService>(sp =>
    {
        var logger = sp.GetRequiredService<ILogger<RabbitMQQueueService>>();
        return new RabbitMQQueueService(rabbitMQConnectionString, logger);
    });
}
else if (queueProvider == "redis" && !string.IsNullOrEmpty(redisConnectionString))
{
    // Use Redis for queuing
    builder.Services.AddScoped<IQueueService, RedisQueueService>();
}
else
{
    // Fallback to null queue service if Redis is not available
    builder.Services.AddScoped<IQueueService, NullQueueService>();
}

// Configure Serilog
builder.Host.UseSerilog((context, configuration) =>
    configuration.ReadFrom.Configuration(context.Configuration));

var app = builder.Build();

// Configure the HTTP request pipeline
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseHttpsRedirection();
app.UseAuthorization();
app.MapControllers();

// Ensure database is created
using (var scope = app.Services.CreateScope())
{
    var dbContext = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
    dbContext.Database.EnsureCreated();
}

app.Run();
