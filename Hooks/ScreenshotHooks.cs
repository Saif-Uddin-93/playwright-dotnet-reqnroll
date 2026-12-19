using Microsoft.Playwright;
using NUnit.Framework;
using Reqnroll;

namespace playwright_dotnet_reqnroll.Hooks;

[Binding]
public class ScreenshotHooks
{
    private readonly IPage _page;
    private readonly ScenarioContext _scenarioContext;

    public ScreenshotHooks(IPage page, ScenarioContext scenarioContext)
    {
        _page = page;
        _scenarioContext = scenarioContext;
    }

    // Order = 100 so this runs before the browser is closed (Order = 20000)
    [AfterScenario(Order = 100)]
    public async Task CaptureScreenshotOnFailure()
    {
        if (_scenarioContext.TestError == null) return;

        var safeTitle = string.Join("_", _scenarioContext.ScenarioInfo.Title.Split(Path.GetInvalidFileNameChars()));
        var path = Path.Combine(AppContext.BaseDirectory, "screenshots", safeTitle + ".png");

        await _page.ScreenshotAsync(new() { Path = path, FullPage = true });
        TestContext.AddTestAttachment(path);
    }
}
