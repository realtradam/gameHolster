Rails.application.routes.draw do
  on_games_host = ->(request) { request.host.casecmp?(Rails.configuration.x.games_host) }
  on_other_hosts = ->(request) { !on_games_host.call(request) }

  constraints on_games_host do
    get 'game/:user/:game/*path/:file', to: 'api/v1/games#show_file', constraints: { file: /[^\/]+/ }
    get 'game/:user/:game/:file', to: 'api/v1/games#show_file', constraints: { file: /[^\/]+/ }
  end

  constraints on_other_hosts do
    get 'tags/index'
    get 'tags/create'
    get 'tags/destroy'

    namespace :api do
      namespace :v1 do

        # GAMES
        post 'games', to: 'games#create'
        get 'games', to: 'games#index'
        get 'games/:user/', to: 'games#show'
        get 'games/:user/:game', to: 'games#show'
        get 'games_img/:user/:game', to: 'games#show_img'
        #resources :games

        # TAGS
        get 'tags', to: 'tags#index'

        # AUTH
        get 'auth/callback', to: 'auth#callback'
        get 'auth/data', to: 'auth#data'
        get 'auth/logout', to: 'auth#logout'

      end
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"
end
