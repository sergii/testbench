Rails.application.routes.draw do
  root "companies#index"
  resource :session, only: %i[new create destroy]
  resource :organization_switch, only: :create
  resource :task_reminder_run, only: :create
  resources :custom_field_definitions, only: %i[index create]
  resources :companies, only: %i[index show new create edit update] do
    resources :notes, only: %i[index create destroy] do
      resources :comments, only: :create
      resource :document, controller: :note_documents, only: :show
    end
    resources :audit_events, only: :index
    resources :company_tags, only: %i[create destroy]
    resource :custom_fields, controller: "company_custom_fields", only: %i[edit update]
    resources :contacts, only: %i[new create]
    resources :deals, only: %i[new create]
    resources :activities, only: %i[new create]
    resources :tasks, only: %i[new create]
  end
  resources :deals, only: %i[update]
  resources :tasks, only: %i[update]
  resource :account_performance_report, only: :show
  resource :pipeline_report, only: %i[show]
  get "up" => "rails/health#show", as: :rails_health_check
end
