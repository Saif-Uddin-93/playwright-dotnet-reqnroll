using Microsoft.Playwright;

namespace playwright_dotnet_reqnroll.Pages;

public class DocsPage
{
    private readonly IPage _page;

    public DocsPage(IPage page) => _page = page;

    public async Task<string> GetTitleAsync() => await _page.TitleAsync();
}
