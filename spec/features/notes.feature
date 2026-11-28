@gherkin @javascript @js
Feature: Customer notes
  Scenario: Add a note about a customer
    Given an existing customer account
    When I open the customer account
    And I write the customer note "Customer prefers email"
    Then I should see "Note created."
    And I should see "Customer prefers email"
