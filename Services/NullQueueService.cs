namespace NetRestApiTemplate.Services;

public class NullQueueService : IQueueService
{
    private readonly ILogger<NullQueueService> _logger;

    public NullQueueService(ILogger<NullQueueService> logger)
    {
        _logger = logger;
    }

    public Task EnqueueAsync<T>(string queueName, T item)
    {
        _logger.LogWarning("Queuing is disabled. Message for queue '{QueueName}' was not queued.", queueName);
        return Task.CompletedTask;
    }

    public Task<T?> DequeueAsync<T>(string queueName)
    {
        _logger.LogWarning("Queuing is disabled. Cannot dequeue from queue '{QueueName}'.", queueName);
        return Task.FromResult<T?>(default);
    }

    public Task<long> GetQueueLengthAsync(string queueName)
    {
        return Task.FromResult(0L);
    }
}
