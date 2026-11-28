class PipelineReportsController < ApplicationController
  def show
    report = PipelineReport.new
    @summary = report.summary
    @counts = report.counts
  end
end
