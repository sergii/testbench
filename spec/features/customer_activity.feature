@gherkin @javascript @js
Feature: Customer activity
  Account managers record customer interactions
  so that colleagues can see the history of an account.

  Scenario: Record a customer meeting
    Given an existing customer account
    When I open the customer account
    And I record a meeting with the note "Discussed renewal options"
    Then I should see "Activity recorded."
    And I should see "Discussed renewal options"
    And the meeting "Discussed renewal options" should be stored in the account
