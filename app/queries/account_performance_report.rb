class AccountPerformanceReport
  def initialize(organization)
    @organization = organization
  end

  def rows
    # Aggregate each association independently to avoid join fan-out.
    deals = Deal.where(company_id: @organization.companies.select(:id))
      .group(:company_id)
      .select("company_id, COUNT(*) AS deal_count, SUM(CASE WHEN stage = 'won' THEN amount_cents ELSE 0 END) AS won_cents")
    tasks = Task.where(company_id: @organization.companies.select(:id))
      .group(:company_id)
      .select("company_id, COUNT(*) FILTER (WHERE status = 'pending') AS pending_tasks")

    @organization.companies
      .joins("LEFT JOIN (#{deals.to_sql}) deal_totals ON deal_totals.company_id = companies.id")
      .joins("LEFT JOIN (#{tasks.to_sql}) task_totals ON task_totals.company_id = companies.id")
      .select("companies.id, companies.name, COALESCE(deal_totals.deal_count, 0) AS deal_count, COALESCE(deal_totals.won_cents, 0) AS won_cents, COALESCE(task_totals.pending_tasks, 0) AS pending_tasks")
      .order(Arel.sql("won_cents DESC, companies.name ASC, companies.id ASC"))
  end
end
