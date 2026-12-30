Rails.application.routes.draw do
  on_games_host = ->(request) { request.host.casecmp?(Rails.configuration.x.games_host) }
  on_other_hosts = ->(request) { !on_games_host.call(request) }
  on_upload_host = ->(request) { request.host.casecmp?(URI(Rails.configuration.x.upload_origin).host) }

  constraints on_games_host do
    get 'game/:user/:game/*path', to: 'api/v1/games#show_file', format: false
  end

  constraints on_other_hosts do
    get 'tags/index'
    get 'tags/create'
    get 'tags/destroy'

    namespace :api do
      namespace :v1 do

        constraints on_upload_host do
          post 'games', to: 'games#create'
        end
        post 'upload_token', to: 'upload_tokens#create'
        get 'games', to: 'games#index'
        get 'games/:user/', to: 'games#show'
        get 'games/:user/:game', to: 'games#show'
        get 'games_img/:user/:game/:type.:format', to: 'games#show_img'
        #resources :games

        # TAGS
        get 'tags', to: 'tags#index'

        get 'auth/data', to: 'auth#data'
        get 'auth/failure', to: 'auth#failure'
        get 'auth/:provider/callback', to: 'auth#callback'
        delete 'auth/logout', to: 'auth#logout'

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
