# Demo data belongs exclusively to development, including when db:prepare loads seeds.
if Rails.env.development?
  [
    ["Acme Labs", "Technology", "hello@acme.example"],
    ["Northwind Logistics", "Logistics", "hello@northwind.example"],
    ["Greenfield Studio", "Design", "hello@greenfield.example"]
  ].each do |name, industry, email|
    company = Company.find_or_create_by!(name: name) { |c| c.metadata = { industry: industry } }
    company.contacts.find_or_create_by!(email: email) { |c| c.name = "Account manager" }
    company.deals.find_or_create_by!(title: "Initial partnership") { |d| d.amount_cents = 120_000; d.stage = :qualified }
    company.activities.find_or_create_by!(body: "Initial discovery call completed.") { |a| a.kind = :call }
  end
end
