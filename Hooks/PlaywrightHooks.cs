using Microsoft.Playwright;
using Reqnroll;
using Reqnroll.BoDi;

namespace playwright_dotnet_reqnroll.Hooks;

[Binding]
public class PlaywrightHooks
{
    private readonly IObjectContainer _container;
    private IPlaywright? _playwright;
    private IBrowser? _browser;
    private IBrowserContext? _context;

    public PlaywrightHooks(IObjectContainer container) => _container = container;

    [BeforeScenario]
    public async Task BeforeScenario()
    {
        _playwright = await Playwright.CreateAsync();
        _browser = await _playwright.Chromium.LaunchAsync(new()
        {
            Headless = false,
            SlowMo = 0
        });
        _context = await _browser.NewContextAsync();
        var page = await _context.NewPageAsync();

        // Makes IPage injectable into step definition constructors
        _container.RegisterInstanceAs<IPage>(page);
    }

    // Order = 20000 so other AfterScenario hooks (e.g. screenshots) run first
    [AfterScenario(Order = 20000)]
    public async Task AfterScenario()
    {
        if (_context != null) await _context.CloseAsync();
        if (_browser != null) await _browser.CloseAsync();
        _playwright?.Dispose();
    }
}
