Rails.application.routes.draw do
  resources :applications, only: %i[create show], param: :token do
    resources :chats, only: %i[create index]
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
