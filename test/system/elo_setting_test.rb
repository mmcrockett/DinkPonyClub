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
    assert_selector '[data-range-value-target=previewK]', text: '10'
    assert_equal 24, EloSetting.current.k_factor
  end

  test 'an incomplete preview leaves all previous ratings and the heading unchanged' do
    sign_in_as players(:zoe), return_to: admin_elo_setting_path
    first_rating = find('[data-range-value-target=previewRating]', match: :first).text
    page.execute_script <<~JS
      window.fetch = () => {
        const id = document.querySelector('[data-range-value-target=previewRating]').dataset.playerId
        return Promise.resolve(new Response(JSON.stringify({ [id]: 9999 }), { status: 200 }))
      }
    JS

    find_field('K factor').set('10')

    assert_text 'The rating preview could not be updated.'
    assert_selector '[data-range-value-target=previewRating]', text: first_rating, match: :first
    assert_selector '[data-range-value-target=previewK]', text: '24'
    assert_selector 'output', text: '10'
  end

  test 'dynamic checkbox previews and saves the selected mode' do
    sign_in_as players(:zoe), return_to: admin_elo_setting_path
    player_id = players(:ada).id
    dynamic_rating = PlayerRatings.new(@season, k_factor: 24, dynamic: true).for(player_id).elo.round

    check 'Dynamic'

    assert_selector '[data-range-value-target=previewDynamic]', text: 'DYNAMIC'
    assert_selector "[data-player-id='#{player_id}'][data-range-value-target='previewRating']",
                    text: dynamic_rating.to_s
    assert_not EloSetting.current.dynamic?
    click_button 'Save K factor'

    assert_text 'Elo K factor saved. Ratings will update across all seasons.'
    assert_predicate EloSetting.current.reload, :dynamic?
  end

  test 'an unavailable sample asks the admin to reload' do
    sign_in_as players(:zoe), return_to: admin_elo_setting_path
    page.execute_script <<~JS
      window.fetch = () => Promise.resolve(new Response(JSON.stringify({ error: "preview_unavailable" }), { status: 422 }))
    JS

    find_field('K factor').set('10')

    assert_text 'Some preview ratings are no longer available. Reload the page to select a new sample.'
    assert_selector '[data-range-value-target=previewK]', text: '24'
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
