using NUnit.Framework;
using Reqnroll;
using playwright_dotnet_reqnroll.Content;
using playwright_dotnet_reqnroll.Journeys;
using playwright_dotnet_reqnroll.Pages;

namespace playwright_dotnet_reqnroll.Steps;

[Binding]
public class SearchSteps
{
    private readonly DocsPage _docsPage;
    private readonly DocsJourney _docs;

    public SearchSteps(DocsPage docsPage, DocsJourney docs)
    {
        _docsPage = docsPage;
        _docs = docs;
    }

    [Given("I open {string}")]
    public async Task GivenIOpen(string url) => await _docs.OpenSiteAsync(url);

    [When("I click the {string} link")]
    public async Task WhenIClickTheLink(string name) => await _docs.ClickLinkAsync(name);

    [Then("the page title should contain {string}")]
    public async Task ThenTitleContains(string text) =>
        Assert.That(await _docsPage.GetTitleAsync(), Does.Contain(text));

    [Given("I am on the Playwright docs")]
    public async Task GivenIAmOnTheDocs() => await _docs.GoToDocsAsync();

    [Then("the page title should match the expected docs title")]
    public async Task ThenTitleMatchesContent() =>
        Assert.That(await _docsPage.GetTitleAsync(), Does.Contain(SiteContent.Docs.ExpectedTitle));
}
