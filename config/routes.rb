Rails.application.routes.draw do
  resources :applications, only: %i[create show index update], param: :token do
    resources :chats, only: %i[create index show], param: :chat_number do
      resources :messages, only: %i[create index show update], param: :message_number do
        collection do
          get :search
        end
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
