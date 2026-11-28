FactoryBot.define do
  factory :task do
    company
    sequence(:title) { |n| "Follow-up #{n}" }
    due_on { Date.current + 7 }
    priority { :normal }
    status { :pending }

    trait :completed do
      status { :completed }
      completed_at { Time.current }
    end
  end
end
