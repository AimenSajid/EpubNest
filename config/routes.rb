Rails.application.routes.draw do
  resource :session
  resources :links do
    patch :toggle_read, on: :member
  end
  resource :user, only: %i[ show destroy ]
  get "sign_up", to: "registrations#new", as: :sign_up
  post "sign_up", to: "registrations#create"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  root "links#index"

  # Any other URL goes back home with a message. Must stay last. /rails/* is left
  # alone because Rails' built-in routes (health check, dev info pages) live there.
  match "*path", to: "errors#not_found", via: :all, constraints: ->(req) { !req.path.start_with?("/rails/") }
end
