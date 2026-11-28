@gherkin @javascript @js
Feature: Customer classification
  Account managers classify customers with tags.

  Scenario: Mark an important account
    Given a customer account ready for classification
    When I open the customer account
    And I add the tag "VIP"
    Then I should see "Tag added."
    And the account should have the tag "vip"
