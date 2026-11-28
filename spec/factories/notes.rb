FactoryBot.define do
  factory :note do
    company
    organization { company.organization }
    notable { company }
    user
    sequence(:body) { |n| "Customer note #{n}" }
  end

  factory :comment do
    note
    user
    sequence(:body) { |n| "Discussion #{n}" }
  end
end
