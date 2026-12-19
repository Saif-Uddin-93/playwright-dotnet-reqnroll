using playwright_dotnet_reqnroll.Content;
using playwright_dotnet_reqnroll.Pages;

namespace playwright_dotnet_reqnroll.Journeys;

public class DocsJourney
{
    private readonly HomePage _home;

    public DocsJourney(HomePage home) => _home = home;

    public async Task OpenSiteAsync(string url) => await _home.OpenAsync(url);

    public async Task ClickLinkAsync(string name) => await _home.ClickNavLinkAsync(name);

    // Example of a composed journey: open the site and land on the docs
    public async Task GoToDocsAsync()
    {
        await OpenSiteAsync(SiteContent.BaseUrl);
        await ClickLinkAsync(SiteContent.Docs.Name);
    }
}
