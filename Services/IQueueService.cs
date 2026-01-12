namespace NetRestApiTemplate.Services;

public interface IQueueService
{
    Task EnqueueAsync<T>(string queueName, T item);
    Task<T?> DequeueAsync<T>(string queueName);
    Task<long> GetQueueLengthAsync(string queueName);
}
