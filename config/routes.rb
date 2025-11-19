Rails.application.routes.draw do
  resources :applications, only: %i[create show], param: :token do
    resources :chats, only: %i[create index], param: :chat_number do
      resources :messages, only: %i[create index] do
        collection do
          get :search
        end
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
