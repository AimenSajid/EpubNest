Rails.application.routes.draw do
  resource :session, only: %i[ new create destroy ] do
    get :password, action: :edit_password
    patch :password, action: :update_password
  end
  resources :books, except: :show do
    member do
      get :file
      get :cover
      get :read
      patch :toggle_read
      patch :progress
    end
    # Saved from the reader's JavaScript, so always JSON.
    resources :bookmarks, only: %i[ create update destroy ], defaults: { format: :json }
  end
  resource :user, only: %i[ show update destroy ]
  get "sign_up", to: "registrations#new", as: :sign_up
  post "sign_up", to: "registrations#create"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  root "books#index"

  # Design comparison pages, never linked from the app (see the explore-variants skill).
  if Rails.env.development?
    get "design-lab/components", to: "design_lab#components", as: :design_lab_components
  end

  # Any other URL goes back home with a message. Must stay last. /rails/* is left
  # alone because Rails' built-in routes (health check, dev info pages) live there.
  match "*path", to: "errors#not_found", via: :all, constraints: ->(req) { !req.path.start_with?("/rails/") }
end
