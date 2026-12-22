require 'application_system_test_case'

class EloSettingTest < ApplicationSystemTestCase
  setup do
    @season = seasons(:fall)
    lineup = Lineup.create!(match: matches(:fall_alpha_bravo), position: 2)
    Game.create!(lineup: lineup, number: 1, home_score: 11, away_score: 9,
                 home_player_a: players(:ada), home_player_b: players(:grace),
                 away_player_a: players(:sam), away_player_b: players(:ben))
  end

  test 'the preview compares current and slider-selected ratings' do
    sign_in_as players(:zoe), return_to: admin_elo_setting_path(season: @season.id)
    preview = find("[data-player-id='#{players(:ada).id}'][data-range-value-target='previewRating']")
    current_rating = PlayerRatings.new(@season).for(players(:ada).id).elo.round
    preview_rating = PlayerRatings.new(@season, k_factor: 10).for(players(:ada).id).elo.round

    assert_equal current_rating.to_s, preview.text

    find_field('K factor').set('10')

    assert_selector 'output', text: '10'
    assert_selector "[data-player-id='#{players(:ada).id}'][data-range-value-target='previewRating']",
                    text: preview_rating.to_s
    assert_equal 24, EloSetting.current.k_factor
  end

  test 'admin can adjust and save the K factor slider' do
    sign_in_as players(:zoe), return_to: admin_elo_setting_path
    slider = find_field('K factor')

    assert_equal '24', slider.value

    slider.set('18')

    assert_selector 'output', text: '18'
    click_button 'Save K factor'

    assert_text 'Elo K factor saved. Ratings will update across all seasons.'
    assert_equal 18, EloSetting.current.k_factor
  end
end
