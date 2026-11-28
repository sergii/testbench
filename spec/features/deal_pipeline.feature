@gherkin @javascript @js
Feature: Deal pipeline
  Sales representatives need to update deal stages
  to keep the sales pipeline accurate.

  Background:
    Given a customer account with a proposal named "Annual renewal"

  Scenario Outline: Close a proposal
    When I open the customer account
    And I change the deal stage to "<stage>"
    Then I should see "Deal updated."
    And the deal should be stored with stage "<stage>"

    Examples:
      | stage |
      | Won   |
      | Lost  |
