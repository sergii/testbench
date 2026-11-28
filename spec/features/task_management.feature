@gherkin @javascript @js
Feature: Customer follow-up tasks
  Account managers need to complete planned follow-ups.

  Scenario: Complete a pending follow-up
    Given a customer account with a pending task named "Send proposal"
    When I open the customer account
    And I complete the pending task
    Then I should see "Task completed."
    And the follow-up task should be completed in the database
