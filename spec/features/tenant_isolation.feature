@gherkin @javascript @js @unauthenticated
Feature: Organization isolation
  CRM users can access only organizations they belong to.

  Scenario: Sign in to a private workspace
    Given a CRM member with an organization
    When I sign in with valid credentials
    Then I should see "Signed in."
    And I should see my organization name

  Scenario: Keep private companies separate
    Given a CRM member with an organization
    And another organization has a company named "Private customer"
    When I sign in with valid credentials
    Then I should not see "Private customer"
