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

    test 'saves and disables dynamic mode' do
      sign_in_as players(:zoe)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '18', dynamic: '1' } }

      assert_predicate EloSetting.current.reload, :dynamic?
      assert_redirected_to admin_elo_setting_path

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '18', dynamic: '0' } }

      assert_not EloSetting.current.reload.dynamic?
    end

    test 'a rejected update displays the saved dynamic mode' do
      sign_in_as players(:zoe)
      EloSetting.current.update!(dynamic: true)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '31', dynamic: '0' } }

      assert_response :unprocessable_content
      assert_select "input[type=checkbox][name='elo_setting[dynamic]'][checked]"
      assert_select 'th', text: /Current Elo \(K=24\), Dynamic/
    end

    test 'rejects blank and unrecognized dynamic values without changing saved settings' do
      sign_in_as players(:zoe)
      EloSetting.current.update!(dynamic: true)

      ['', 'invalid'].each do |dynamic|
        patch admin_elo_setting_path, params: { elo_setting: { k_factor: '18', dynamic: dynamic } }

        assert_response :unprocessable_content
        assert_select '.text-red-700', text: /Dynamic/
        assert_equal 24, EloSetting.current.reload.k_factor
        assert_predicate EloSetting.current, :dynamic?
      end
    end

    test 'omitting dynamic from an update preserves the saved mode' do
      sign_in_as players(:zoe)
      EloSetting.current.update!(dynamic: true)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '18' } }

      assert_redirected_to admin_elo_setting_path
      assert_predicate EloSetting.current.reload, :dynamic?
    end

    test 'rejects a K factor outside the slider range' do
      sign_in_as players(:zoe)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '31' } }

      assert_response :unprocessable_content
      assert_equal 24, EloSetting.current.k_factor
      assert_select "input[type=range][value='24']"
      assert_select 'output', text: '24'
      assert_select 'th', text: 'Current Elo (K=24)'
    end

    test 'keeps the validation error and saved preview heading after a rejected update' do
      sign_in_as players(:zoe)

      patch admin_elo_setting_path, params: { elo_setting: { k_factor: '31' } }

      assert_select '.text-red-700', text: /K factor/
      assert_select '[data-range-value-target=previewK]', text: '24'
    end

    test 'previews ratings with another K factor without saving it' do
      sign_in_as players(:zoe)
      play_scorecard_game

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10,
                                         player_ids: [players(:ada).id.to_s]), as: :json

      assert_response :success
      current_rating = PlayerRatings.new(seasons(:fall)).for(players(:ada).id).elo
      preview_rating = response.parsed_body.fetch(players(:ada).id.to_s)

      assert_operator current_rating, :>, preview_rating
      assert_equal 24, EloSetting.current.k_factor
    end

    test 'previews dynamic mode without saving it' do
      sign_in_as players(:zoe)
      play_scorecard_game
      lineup = Lineup.find_by!(match: matches(:fall_alpha_bravo), position: 2)
      Game.create!(lineup: lineup, number: 2, home_score: 11, away_score: 9,
                   home_player_a: players(:ada), home_player_b: players(:grace),
                   away_player_a: players(:sam), away_player_b: players(:ben))
      player_id = players(:ada).id

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 24, dynamic: 1,
                                         player_ids: [player_id.to_s]), as: :json

      assert_response :success
      assert_equal PlayerRatings.new(seasons(:fall), k_factor: 24, dynamic: true).for(player_id).elo.round,
                   response.parsed_body.fetch(player_id.to_s)
      assert_not EloSetting.current.dynamic?
    end

    test 'preview rejects blank and unrecognized dynamic values' do
      sign_in_as players(:zoe)

      ['', 'invalid'].each do |dynamic|
        get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 24, dynamic: dynamic,
                                           player_ids: [players(:ada).id.to_s]), as: :json

        assert_response :unprocessable_content
        assert(response.parsed_body.fetch('errors').any? { |error| error.include?('Dynamic') })
      end
    end

    test 'omitting dynamic from preview uses fixed mode even when dynamic is saved' do
      sign_in_as players(:zoe)
      EloSetting.current.update!(dynamic: true)
      player_id = players(:ada).id

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 24,
                                         player_ids: [player_id.to_s]), as: :json

      assert_response :success
      assert_equal PlayerRatings.new(seasons(:fall), k_factor: 24, dynamic: false).for(player_id).elo.round,
                   response.parsed_body.fetch(player_id.to_s)
    end

    test 'the preview continues to rate displayed players if the sample changes' do
      sign_in_as players(:zoe)
      player = players(:ada)
      player.update!(status: :inactive)

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10,
                                         player_ids: [player.id.to_s]), as: :json

      assert_response :success
      assert response.parsed_body.key?(player.id.to_s)
    end

    test 'the preview asks for a reload when a displayed player is no longer rated' do
      sign_in_as players(:zoe)

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10,
                                         player_ids: [players(:zoe).id.to_s]), as: :json

      assert_response :unprocessable_content
      assert_equal 'preview_unavailable', response.parsed_body['error']
    end

    test 'the preview rejects oversized or duplicate samples' do
      sign_in_as players(:zoe)
      player_id = players(:ada).id.to_s

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10,
                                         player_ids: [player_id, player_id]), as: :json

      assert_response :unprocessable_content

      get preview_admin_elo_setting_path(season: seasons(:fall).id, k_factor: 10,
                                         player_ids: (1..21).map(&:to_s)), as: :json

      assert_response :unprocessable_content
    end

    test 'the preview uses the latest season with games' do
      sign_in_as players(:zoe)
      future = Season.create!(name: 'Future', starts_on: seasons(:fall).starts_on + 1.year, lines_per_match: 4)

      get admin_elo_setting_path(season: seasons(:spring).id)

      assert_response :success
      assert_select 'p', text: /Fall 2026, the latest season with games/
      assert_select "a[title='Teams'][href='#{season_teams_path(future)}']"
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
