Rails.application.routes.draw do
  resource :session
  resources :books, except: :show do
    member do
      get :file
      get :read
      patch :toggle_read
    end
  end
  resources :links do
    patch :toggle_read, on: :member # on: :member tells Rails that a custom route is for one specific record, so its URL includes that record's :id
  end
  resource :user, only: %i[ show update destroy ]
  get "sign_up", to: "registrations#new", as: :sign_up
  post "sign_up", to: "registrations#create"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  root "books#index"

  # Any other URL goes back home with a message. Must stay last. /rails/* is left
  # alone because Rails' built-in routes (health check, dev info pages) live there.
  match "*path", to: "errors#not_found", via: :all, constraints: ->(req) { !req.path.start_with?("/rails/") }
end
