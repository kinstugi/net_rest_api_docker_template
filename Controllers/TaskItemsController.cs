using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using NetRestApiTemplate.Data;
using NetRestApiTemplate.Models;
using NetRestApiTemplate.Services;

namespace NetRestApiTemplate.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TaskItemsController : ControllerBase
{
    private readonly ApplicationDbContext _context;
    private readonly ICacheService _cacheService;
    private readonly IQueueService _queueService;
    private readonly ILogger<TaskItemsController> _logger;

    public TaskItemsController(
        ApplicationDbContext context,
        ICacheService cacheService,
        IQueueService queueService,
        ILogger<TaskItemsController> logger)
    {
        _context = context;
        _cacheService = cacheService;
        _queueService = queueService;
        _logger = logger;
    }

    [HttpGet]
    public async Task<ActionResult<IEnumerable<TaskItem>>> GetTaskItems()
    {
        const string cacheKey = "taskitems_all";
        
        var cached = await _cacheService.GetAsync<List<TaskItem>>(cacheKey);
        if (cached != null)
        {
            _logger.LogInformation("Returning cached task items");
            return Ok(cached);
        }

        var items = await _context.TaskItems.ToListAsync();
        await _cacheService.SetAsync(cacheKey, items, TimeSpan.FromMinutes(5));
        
        return Ok(items);
    }

    [HttpGet("{id}")]
    public async Task<ActionResult<TaskItem>> GetTaskItem(int id)
    {
        var cacheKey = $"taskitem_{id}";
        
        var cached = await _cacheService.GetAsync<TaskItem>(cacheKey);
        if (cached != null)
        {
            return Ok(cached);
        }

        var item = await _context.TaskItems.FindAsync(id);
        if (item == null)
        {
            return NotFound();
        }

        await _cacheService.SetAsync(cacheKey, item, TimeSpan.FromMinutes(5));
        return Ok(item);
    }

    [HttpPost]
    public async Task<ActionResult<TaskItem>> CreateTaskItem(TaskItem item)
    {
        item.CreatedAt = DateTime.UtcNow;
        _context.TaskItems.Add(item);
        await _context.SaveChangesAsync();

        // Invalidate cache
        await _cacheService.RemoveAsync("taskitems_all");

        // Enqueue notification
        await _queueService.EnqueueAsync("task_created", new
        {
            TaskId = item.Id,
            Title = item.Title,
            CreatedAt = item.CreatedAt
        });

        _logger.LogInformation("Task item {TaskId} created and queued", item.Id);

        return CreatedAtAction(nameof(GetTaskItem), new { id = item.Id }, item);
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> UpdateTaskItem(int id, TaskItem item)
    {
        if (id != item.Id)
        {
            return BadRequest();
        }

        var existingItem = await _context.TaskItems.FindAsync(id);
        if (existingItem == null)
        {
            return NotFound();
        }

        existingItem.Title = item.Title;
        existingItem.Description = item.Description;
        existingItem.IsCompleted = item.IsCompleted;
        existingItem.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync();

        // Invalidate cache
        await _cacheService.RemoveAsync("taskitems_all");
        await _cacheService.RemoveAsync($"taskitem_{id}");

        // Enqueue update notification
        await _queueService.EnqueueAsync("task_updated", new
        {
            TaskId = item.Id,
            Title = item.Title,
            UpdatedAt = existingItem.UpdatedAt
        });

        return NoContent();
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> DeleteTaskItem(int id)
    {
        var item = await _context.TaskItems.FindAsync(id);
        if (item == null)
        {
            return NotFound();
        }

        _context.TaskItems.Remove(item);
        await _context.SaveChangesAsync();

        // Invalidate cache
        await _cacheService.RemoveAsync("taskitems_all");
        await _cacheService.RemoveAsync($"taskitem_{id}");

        // Enqueue deletion notification
        await _queueService.EnqueueAsync("task_deleted", new
        {
            TaskId = id,
            DeletedAt = DateTime.UtcNow
        });

        return NoContent();
    }

    [HttpGet("queue/stats")]
    public async Task<ActionResult<object>> GetQueueStats()
    {
        var taskCreatedLength = await _queueService.GetQueueLengthAsync("task_created");
        var taskUpdatedLength = await _queueService.GetQueueLengthAsync("task_updated");
        var taskDeletedLength = await _queueService.GetQueueLengthAsync("task_deleted");

        return Ok(new
        {
            TaskCreated = taskCreatedLength,
            TaskUpdated = taskUpdatedLength,
            TaskDeleted = taskDeletedLength
        });
    }
}
