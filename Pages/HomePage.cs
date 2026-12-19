using Microsoft.Playwright;

namespace playwright_dotnet_reqnroll.Pages;

public class HomePage
{
    private readonly IPage _page;

    public HomePage(IPage page) => _page = page;

    public async Task OpenAsync(string url) => await _page.GotoAsync(url);

    public async Task ClickNavLinkAsync(string name) =>
        await _page.GetByRole(AriaRole.Link, new() { Name = name }).First.ClickAsync();
}
