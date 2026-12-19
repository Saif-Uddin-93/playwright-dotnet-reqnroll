Feature: Search

Scenario: Search for Playwright docs
    Given I open "https://playwright.dev"
    When I click the "Docs" link
    Then the page title should contain "Installation"

Scenario: Navigate to the docs using a journey
    Given I am on the Playwright docs
    Then the page title should match the expected docs title
