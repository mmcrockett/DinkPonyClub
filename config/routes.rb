# frozen_string_literal: true

Rails.application.routes.draw do
  resource :pony_express_response, only: :update
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get 'up' => 'rails/health#show', as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  get 'manifest' => 'rails/pwa#manifest', as: :pwa_manifest
  get 'service-worker' => 'rails/pwa#service_worker', as: :pwa_service_worker

  resources :seasons, only: %i[index show] do
    resource :standings, only: :show
    resource :matchup, only: :show
    resources :match_nights, only: :index, path: 'schedule'
    resources :players, only: %i[index show]
    resources :teams, only: %i[index show edit update]
  end
  resources :matches, only: %i[show edit update] do
    resources :lineups, param: :position, only: [] do
      resources :games, param: :number, only: :update
    end
  end
  get   'matches/:match_id/teams/:team_id/subs', to: 'lineup_plans#subs', as: :match_team_subs
  patch 'matches/:match_id/teams/:team_id/subs/:player_id', to: 'lineup_plans#sub_status', as: :match_team_sub
  get   'matches/:match_id/teams/:team_id/odds', to: 'lineup_plans#odds', as: :match_team_odds
  patch 'matches/:match_id/teams/:team_id/lineup', to: 'lineup_plans#update', as: :match_team_lineup
  resources :players, only: %i[index show]
  get 'schools/:id/icon', to: 'school_icons#show', as: :school_icon
  get 'teams/:id/logo', to: 'team_logos#show', as: :team_logo
  get 'rules', to: 'rules#show', as: :rules
  resources :photos, only: :index
  get 'standings', to: 'standings#show', as: :standings
  get 'matchup', to: 'matchups#show', as: :matchup

  get 'schedule.ics', to: 'calendars#show', as: :schedule_calendar, format: false, defaults: { format: :ics }
  resources :match_nights, only: %i[index show], path: 'schedule' do
    resources :photos, only: %i[create show destroy] do
      get :thumbnail, on: :member
    end
    resource :availability, only: %i[update]
    patch 'availability/:player_id', to: 'availabilities#update_for_player', as: :player_availability
  end

  get    'auth/google_oauth2/callback', to: 'sessions#create'
  get    'auth/failure', to: 'sessions#failure'
  get    'test/sign_in/:player_id', to: 'test_sessions#create', as: :test_sign_in if Rails.env.local?
  delete 'sign_out', to: 'sessions#destroy', as: :sign_out
  get    'sign_in', to: 'sessions#new', as: :sign_in
  resource :magic_link, only: %i[create show], path: 'sign_in/link' do
    post :redeem
  end
  resource :profile, only: %i[show update] do
    resource :calendar_token, only: %i[create]
  end

  namespace :admin do
    root 'dashboards#show'
    resources :players, only: %i[index new create edit update] do
      resource :charges, only: %i[update]
      resource :payment_request, only: %i[create]
    end
    resources :match_nights, only: %i[new create edit update] do
      patch :cancel, on: :member
      resources :match_slots, only: %i[create destroy]
      resource :court_schedule, only: :update
      resource :playoff_bracket, only: :create do
        post :final
      end
      resources :matches, only: %i[create update destroy]
    end
    resources :matches, only: [] do
      resource :players, only: %i[edit update], controller: 'match_players'
    end
    resource :payment_requests, only: %i[create]
    resource :announcement, only: %i[new create]
    resource :player_import, only: %i[new create]
    resource :elo_setting, only: %i[show update] do
      get :preview, on: :collection
    end
    resources :fees, only: %i[index create destroy]
    resources :schools, only: %i[index create update destroy]
    resource :roster, only: %i[show update]
  end

  # Defines the root path route ("/")
  root 'home#index'
end
