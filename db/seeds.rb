# Demo data belongs exclusively to development, including when db:prepare loads seeds.
if Rails.env.development?
  organization = Organization.find_or_create_by!(slug: "demo") { |record| record.name = "Demo Organization" }
  user = User.find_or_create_by!(email: "owner@example.test") do |record|
    record.name = "Demo Owner"
    record.password = "testbench-demo-password"
  end
  Membership.find_or_create_by!(organization: organization, user: user) { |record| record.role = :owner }
  [
    ["Acme Labs", "Technology", "hello@acme.example"],
    ["Northwind Logistics", "Logistics", "hello@northwind.example"],
    ["Greenfield Studio", "Design", "hello@greenfield.example"]
  ].each do |name, industry, email|
    company = organization.companies.find_or_create_by!(name: name) { |c| c.metadata = { industry: industry } }
    company.contacts.find_or_create_by!(email: email) { |c| c.name = "Account manager" }
    company.deals.find_or_create_by!(title: "Initial partnership") { |d| d.amount_cents = 120_000; d.stage = :qualified }
    company.activities.find_or_create_by!(body: "Initial discovery call completed.") { |a| a.kind = :call }
  end
end
