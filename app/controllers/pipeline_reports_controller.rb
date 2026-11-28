class PipelineReportsController < ApplicationController
  def show
    report = PipelineReport.new(current_organization.deals)
    @summary = report.summary
    @counts = report.counts
  end
end
