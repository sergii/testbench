FactoryBot.define do
  factory :tag do
    organization { TestbenchSpecContext.organization || association(:organization) }
    sequence(:name) { |n| "tag-#{n}" }
  end

  factory :custom_field_definition do
    organization { TestbenchSpecContext.organization || association(:organization) }
    sequence(:key) { |n| "field_#{n}" }
    sequence(:label) { |n| "Field #{n}" }
    field_type { "text" }

    trait(:integer) { field_type { "integer" } }
    trait(:boolean) { field_type { "boolean" } }
  end
end
