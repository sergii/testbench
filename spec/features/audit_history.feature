@gherkin @javascript @js
Feature: Traceable CRM changes
  Scenario: View a deal stage change
    Given an account with a prospect deal ready for auditing
    When I open the customer account
    And I mark the audited deal as won
    And I open the audit history
    Then I should see "prospect to won"
