#!/usr/bin/env bash
# Scaffolds a Playwright + Reqnroll (NUnit) test project on .NET 11.
# Run it from inside the (empty) folder you want the project created in.
# The project is created in the current folder and named after it,
# e.g. in ./playwright-dotnet-practice the project is playwright-dotnet-practice.
# Usage: ./setup-playwright-reqnroll.sh [ProjectName]
set -euo pipefail

PROJECT="${1:-$(basename "$PWD")}"
TFM="net11.0"
# C# namespaces cannot contain hyphens etc., so sanitize the project name
NS="$(echo "$PROJECT" | sed -E 's/[^A-Za-z0-9_.]/_/g; s/^([0-9])/_\1/')"

# --- Preflight -------------------------------------------------------------
if ! command -v dotnet >/dev/null 2>&1; then
  echo "error: dotnet SDK not found. Install the .NET 11 SDK first." >&2
  exit 1
fi

if ! dotnet --list-sdks | grep -q '^11\.'; then
  echo "error: no .NET 11 SDK found. Installed SDKs:" >&2
  dotnet --list-sdks >&2
  exit 1
fi

if compgen -G "*.csproj" > /dev/null; then
  echo "error: a .csproj already exists in $PWD. Run this in a folder without a project." >&2
  exit 1
fi

# --- Create project --------------------------------------------------------
echo ">> Creating NUnit project '$PROJECT' targeting $TFM"
dotnet new nunit -n "$PROJECT" -f "$TFM" -o .

echo ">> Creating solution"
dotnet new sln -n "$PROJECT" -o .
dotnet sln add "$PROJECT.csproj"

# Remove the template's sample test
rm -f UnitTest1.cs Tests.cs

# --- Packages --------------------------------------------------------------
echo ">> Adding NuGet packages"
dotnet add package Reqnroll
dotnet add package Reqnroll.NUnit
dotnet add package Microsoft.Playwright

# --- Folders ---------------------------------------------------------------
mkdir -p Features Hooks Journeys Steps Pages Models Content

# --- reqnroll.json ---------------------------------------------------------
cat > reqnroll.json <<EOF
{
  "\$schema": "https://schemas.reqnroll.net/reqnroll-config-latest.json",
  "language": {
    "feature": "en-US"
  }
}
EOF

# --- Feature file ----------------------------------------------------------
cat > Features/Search.feature <<EOF
Feature: Search

Scenario: Search for Playwright docs
    Given I open "https://playwright.dev"
    When I click the "Docs" link
    Then the page title should contain "Installation"

Scenario: Navigate to the docs using a journey
    Given I am on the Playwright docs
    Then the page title should match the expected docs title
EOF

# --- Hooks -----------------------------------------------------------------
cat > Hooks/PlaywrightHooks.cs <<EOF
using Microsoft.Playwright;
using Reqnroll;
using Reqnroll.BoDi;

namespace ${NS}.Hooks;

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
        _browser = await _playwright.Chromium.LaunchAsync(new() { Headless = true });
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
EOF

cat > Hooks/ScreenshotHooks.cs <<EOF
using Microsoft.Playwright;
using NUnit.Framework;
using Reqnroll;

namespace ${NS}.Hooks;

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
EOF

cat > Hooks/TestRunHooks.cs <<EOF
using Reqnroll;

namespace ${NS}.Hooks;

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
EOF

# --- Models ----------------------------------------------------------------
# Plain data types (records/DTOs) shared across pages, journeys and content.
cat > Models/NavLink.cs <<EOF
namespace ${NS}.Models;

public record NavLink(string Name, string ExpectedTitle);
EOF

# --- Content ---------------------------------------------------------------
# Test data and expected copy (URLs, titles, texts) in one place.
cat > Content/SiteContent.cs <<EOF
using ${NS}.Models;

namespace ${NS}.Content;

public static class SiteContent
{
    public const string BaseUrl = "https://playwright.dev";

    public static readonly NavLink Docs = new("Docs", "Installation");
}
EOF

# --- Pages -----------------------------------------------------------------
# Page objects: locators and low-level interactions for one page each.
cat > Pages/HomePage.cs <<EOF
using Microsoft.Playwright;

namespace ${NS}.Pages;

public class HomePage
{
    private readonly IPage _page;

    public HomePage(IPage page) => _page = page;

    public async Task OpenAsync(string url) => await _page.GotoAsync(url);

    public async Task ClickNavLinkAsync(string name) =>
        await _page.GetByRole(AriaRole.Link, new() { Name = name }).First.ClickAsync();
}
EOF

cat > Pages/DocsPage.cs <<EOF
using Microsoft.Playwright;

namespace ${NS}.Pages;

public class DocsPage
{
    private readonly IPage _page;

    public DocsPage(IPage page) => _page = page;

    public async Task<string> GetTitleAsync() => await _page.TitleAsync();
}
EOF

# --- Journeys --------------------------------------------------------------
# A journey is a reusable multi-step user flow. Reqnroll's DI container
# creates it automatically when a step class asks for it in its constructor.
cat > Journeys/DocsJourney.cs <<EOF
using ${NS}.Content;
using ${NS}.Pages;

namespace ${NS}.Journeys;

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
EOF

# --- Step definitions ------------------------------------------------------
cat > Steps/SearchSteps.cs <<EOF
using NUnit.Framework;
using Reqnroll;
using ${NS}.Content;
using ${NS}.Journeys;
using ${NS}.Pages;

namespace ${NS}.Steps;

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
EOF

# --- Build and install browsers -------------------------------------------
echo ">> Building"
dotnet build

echo ">> Installing Playwright browsers"
PW_SCRIPT="bin/Debug/${TFM}/playwright.ps1"
if command -v pwsh >/dev/null 2>&1; then
  pwsh "$PW_SCRIPT" install
else
  echo "   pwsh not found; falling back to the Playwright CLI dotnet tool"
  dotnet tool install --global Microsoft.Playwright.CLI || true
  playwright install
fi

echo
echo "Done. Run the tests with:"
echo "  dotnet test"
