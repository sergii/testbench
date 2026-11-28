@gherkin @javascript @js
Feature: Company management
  Sales representatives need a searchable list of companies
  so they can maintain customer accounts and find relevant prospects.

  Scenario: Register a new company
    Given I am on the CRM company list
    When I register a company named "Atlas Systems" in the "Technology" industry
    Then I should see "Company created."
    And the company "Atlas Systems" should be stored in the "Technology" industry

  Scenario: Find companies by industry
    Given a company named "Atlas Systems" in the "Technology" industry
    And a company named "Harbor Retail" in the "Retail" industry
    When I filter the company list by "Technology"
    Then I should see "Atlas Systems"
    And I should not see "Harbor Retail"
