using RabbitMQ.Client;
using System.Text;
using System.Text.Json;

namespace NetRestApiTemplate.Services;

public class RabbitMQQueueService : IQueueService, IDisposable
{
    private readonly IConnection _connection;
    private readonly IModel _channel;
    private readonly ILogger<RabbitMQQueueService> _logger;

    public RabbitMQQueueService(string connectionString, ILogger<RabbitMQQueueService> logger)
    {
        _logger = logger;
        var factory = new ConnectionFactory
        {
            Uri = new Uri(connectionString)
        };
        
        _connection = factory.CreateConnection();
        _channel = _connection.CreateModel();
    }

    public async Task EnqueueAsync<T>(string queueName, T item)
    {
        await Task.Run(() =>
        {
            _channel.QueueDeclare(
                queue: queueName,
                durable: true,
                exclusive: false,
                autoDelete: false,
                arguments: null);

            var serialized = JsonSerializer.Serialize(item);
            var body = Encoding.UTF8.GetBytes(serialized);

            var properties = _channel.CreateBasicProperties();
            properties.Persistent = true;

            _channel.BasicPublish(
                exchange: "",
                routingKey: queueName,
                basicProperties: properties,
                body: body);

            _logger.LogInformation("Message enqueued to {QueueName}", queueName);
        });
    }

    public async Task<T?> DequeueAsync<T>(string queueName)
    {
        return await Task.Run(() =>
        {
            _channel.QueueDeclare(
                queue: queueName,
                durable: true,
                exclusive: false,
                autoDelete: false,
                arguments: null);

            var result = _channel.BasicGet(queueName, autoAck: true);
            
            if (result == null)
                return default;

            var body = result.Body.ToArray();
            var message = Encoding.UTF8.GetString(body);
            
            _logger.LogInformation("Message dequeued from {QueueName}", queueName);
            return JsonSerializer.Deserialize<T>(message);
        });
    }

    public async Task<long> GetQueueLengthAsync(string queueName)
    {
        return await Task.Run(() =>
        {
            _channel.QueueDeclare(
                queue: queueName,
                durable: true,
                exclusive: false,
                autoDelete: false,
                arguments: null);

            var result = _channel.QueueDeclarePassive(queueName);
            return result.MessageCount;
        });
    }

    public void Dispose()
    {
        _channel?.Close();
        _channel?.Dispose();
        _connection?.Close();
        _connection?.Dispose();
    }
}
