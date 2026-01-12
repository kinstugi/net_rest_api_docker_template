using StackExchange.Redis;
using System.Text.Json;

namespace NetRestApiTemplate.Services;

public class RedisQueueService : IQueueService
{
    private readonly IConnectionMultiplexer _redis;

    public RedisQueueService(IConnectionMultiplexer redis)
    {
        _redis = redis;
    }

    public async Task EnqueueAsync<T>(string queueName, T item)
    {
        var db = _redis.GetDatabase();
        var serialized = JsonSerializer.Serialize(item);
        await db.ListRightPushAsync(queueName, serialized);
    }

    public async Task<T?> DequeueAsync<T>(string queueName)
    {
        var db = _redis.GetDatabase();
        var value = await db.ListLeftPopAsync(queueName);
        
        if (value.IsNullOrEmpty)
            return default;

        return JsonSerializer.Deserialize<T>(value!);
    }

    public async Task<long> GetQueueLengthAsync(string queueName)
    {
        var db = _redis.GetDatabase();
        return await db.ListLengthAsync(queueName);
    }
}
