class AccountPerformanceReportsController < ApplicationController
  def show
    @rows = AccountPerformanceReport.new(current_organization).rows
  end
end
