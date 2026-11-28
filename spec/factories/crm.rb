FactoryBot.define do
  factory :company do
    organization { TestbenchSpecContext.organization || association(:organization) }
    sequence(:name) { |n| "Company #{n}" }
    website { "https://example.test" }
    metadata { { industry: "Technology" } }

    trait :with_pipeline do
      after(:create) do |company|
        create_list(:contact, 3, company: company)
        create_list(:deal, 3, company: company)
        create_list(:activity, 2, company: company)
      end
    end
  end

  factory :contact do
    company
    sequence(:name) { |n| "Contact #{n}" }
    sequence(:email) { |n| "contact#{n}@example.test" }
    phone { "+1 555 0100" }
  end

  factory :deal do
    company
    sequence(:title) { |n| "Deal #{n}" }
    amount_cents { 100_000 }
    stage { :prospect }

    trait :won do
      stage { :won }
    end
  end

  factory :activity do
    company
    kind { :note }
    body { "Synthetic customer interaction" }
  end
end
