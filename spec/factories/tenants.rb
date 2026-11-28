FactoryBot.define do
  factory :organization do
    sequence(:name) { |n| "Organization #{n}" }
    sequence(:slug) { |n| "organization-#{n}" }
  end

  factory :user do
    sequence(:name) { |n| "User #{n}" }
    sequence(:email) { |n| "user#{n}@example.test" }
    password { "testbench-spec-password" }
  end

  factory :membership do
    organization
    user
    role { :member }
    trait(:owner) { role { :owner } }
    trait(:viewer) { role { :viewer } }
  end
end
