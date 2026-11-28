Rails.application.routes.draw do
  root "companies#index"
  resources :companies, only: %i[index show new create edit update] do
    resources :contacts, only: %i[new create]
    resources :deals, only: %i[new create]
    resources :activities, only: %i[new create]
  end
  resources :deals, only: %i[update]
  get "up" => "rails/health#show", as: :rails_health_check
end
