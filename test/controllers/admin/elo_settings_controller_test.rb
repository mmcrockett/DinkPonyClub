require 'test_helper'

module Admin
  class EloSettingsControllerTest < ActionDispatch::IntegrationTest
    test 'redirects a non-admin' do
      sign_in_as players(:ada)

      get admin_elo_setting_path

      assert_redirected_to root_path
    end

    test 'shows the current K factor in a bounded integer slider' do
      sign_in_as players(:zoe)

      get admin_elo_setting_path

      assert_response :success
      assert_select "input[type=range][min='5'][max='30'][step='1'][value='24']"
      assert_select 'output', text: '24'
    end

    test 'saves the global K factor' do
      sign_in_as players(:zoe)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '18' } }

      assert_redirected_to admin_elo_setting_path
      assert_equal 18, EloSetting.current.k_factor
    end

    test 'rejects a K factor outside the slider range' do
      sign_in_as players(:zoe)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '31' } }

      assert_response :unprocessable_content
      assert_equal 24, EloSetting.current.k_factor
    end

    test 'previews ratings with another K factor without saving it' do
      sign_in_as players(:zoe)
      play_scorecard_game

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10), as: :json

      assert_response :success
      current_rating = PlayerRatings.new(seasons(:fall)).for(players(:ada).id).elo
      preview_rating = response.parsed_body.fetch(players(:ada).id.to_s)

      assert_operator current_rating, :>, preview_rating
      assert_equal 24, EloSetting.current.k_factor
    end

    test 'the preview uses the latest season with games' do
      sign_in_as players(:zoe)
      Season.create!(name: 'Future', starts_on: seasons(:fall).starts_on + 1.year, lines_per_match: 4)

      get admin_elo_setting_path(season: seasons(:spring).id)

      assert_response :success
      assert_select 'p', text: /Fall 2026, the latest season with games/
    end

    test 'rejects an invalid preview K factor' do
      sign_in_as players(:zoe)

      get preview_admin_elo_setting_path(k_factor: 31), as: :json

      assert_response :unprocessable_content
    end

    private

    def play_scorecard_game
      lineup = Lineup.create!(match: matches(:fall_alpha_bravo), position: 2)
      Game.create!(lineup: lineup, number: 1, home_score: 11, away_score: 9,
                   home_player_a: players(:ada), home_player_b: players(:grace),
                   away_player_a: players(:sam), away_player_b: players(:ben))
    end
  end
end
