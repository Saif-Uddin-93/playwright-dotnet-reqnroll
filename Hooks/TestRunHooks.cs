using Reqnroll;

namespace playwright_dotnet_reqnroll.Hooks;

[Binding]
public class TestRunHooks
{
    // Runs once before the whole test run
    [BeforeTestRun]
    public static void BeforeTestRun() =>
        Directory.CreateDirectory(Path.Combine(AppContext.BaseDirectory, "screenshots"));

    // Runs once after the whole test run
    [AfterTestRun]
    public static void AfterTestRun()
    {
        // e.g. publish reports or clean up shared test data
    }
}
