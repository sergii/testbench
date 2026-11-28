step "I am on the CRM company list" do
  visit root_path
end

step "I register a company named :name in the :industry industry" do |name, industry|
  click_link "New company"
  fill_in "Name", with: name
  fill_in "Industry", with: industry
  click_button "Create Company"
end

step "the company :name should be stored in the :industry industry" do |name, industry|
  expect(Company.find_by!(name: name).metadata.fetch("industry")).to eq(industry)
end

step "a company named :name in the :industry industry" do |name, industry|
  create(:company, name: name, metadata: { industry: industry })
end

step "I filter the company list by :industry" do |industry|
  visit root_path
  fill_in "Industry", with: industry
  click_button "Filter"
  expect(page).to have_current_path(companies_path, ignore_query: true)
end

step "I should see :text" do |text|
  expect(page).to have_content(text)
end

step "I should not see :text" do |text|
  expect(page).to have_no_content(text)
end

step "a customer account with a proposal named :title" do |title|
  @company = create(:company)
  @deal = create(:deal, company: @company, title: title, stage: :proposal)
end

step "an existing customer account" do
  @company = create(:company)
end

step "I open the customer account" do
  visit company_path(@company)
  expect(page).to have_content(@company.name)
end

step "I change the deal stage to :stage" do |stage|
  select stage, from: "Stage for #{@deal.title}"
  click_button "Update stage"
end

step "the deal should be stored with stage :stage" do |stage|
  expect(@deal.reload.stage).to eq(stage.downcase)
end

step "I record a meeting with the note :body" do |body|
  click_link "Record activity"
  select "Meeting", from: "Kind"
  fill_in "Body", with: body
  click_button "Record activity"
end

step "the meeting :body should be stored in the account" do |body|
  expect(@company.activities.find_by!(body: body)).to be_meeting
end

step "a customer account with a pending task named :title" do |title|
  @company = create(:company)
  @task = create(:task, company: @company, title: title)
end

step "I complete the pending task" do
  within("#task_#{@task.id}") { click_button "Complete task" }
end

step "the follow-up task should be completed in the database" do
  expect(@task.reload).to be_completed
end

step "a CRM member with an organization" do
  create_tenant(role: :member)
end

step "I sign in with valid credentials" do
  sign_in_browser(@membership)
end

step "I should see my organization name" do
  expect(page).to have_content(@membership.organization.name)
end

step "another organization has a company named :name" do |name|
  create(:company, name: name, organization: create(:organization))
end

step "a customer account ready for classification" do
  @company = create(:company)
end

step "I add the tag :name" do |name|
  fill_in "Tag name", with: name
  click_button "Add tag"
end

step "the account should have the tag :name" do |name|
  expect(@company.tags.reload.pluck(:name)).to include(name)
end

step "an account with a prospect deal ready for auditing" do
  @company = create(:company)
  @audited_deal = create(:deal, company: @company)
end

step "I mark the audited deal as won" do
  select "Won", from: "Stage for #{@audited_deal.title}"
  click_button "Update stage"
  expect(page).to have_content("Deal updated.")
end

step "I open the audit history" do
  click_link "Audit history"
end

step "I write the customer note :body" do |body|
  click_link "Notes and documents"
  fill_in "Note body", with: body
  click_button "Create note"
end
