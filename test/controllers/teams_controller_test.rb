require 'test_helper'

class TeamsControllerTest < ActionDispatch::IntegrationTest
  setup do
    mock_google_auth(email: players(:ada).email)
    post '/auth/google_oauth2'
    follow_redirect!
  end

  test 'redirects to root when signed out' do
    delete sign_out_path

    get season_teams_path(seasons(:fall))

    assert_redirected_to root_path
  end

  test 'index lists the season teams with their record' do
    get season_teams_path(seasons(:fall))

    assert_response :success
    assert_select "li##{dom_id(teams(:alpha))} a[href='#{season_team_path(seasons(:fall), teams(:alpha))}']",
                  text: teams(:alpha).name
    assert_select "li##{dom_id(teams(:alpha))}", text: /1-0-0/
    assert_select "li##{dom_id(teams(:bravo))}", text: /0-1-0/
  end

  test 'all time lists every team but links only the season teams' do
    get season_teams_path(seasons(:fall), period: 'lifetime')

    assert_select 'nav[aria-label=Breadcrumb] summary', text: /All time/
    assert_select "li##{dom_id(teams(:alpha))} a", text: teams(:alpha).name
    assert_select "li##{dom_id(teams(:sc_home))}", text: /#{teams(:sc_home).name}/
    assert_select "li##{dom_id(teams(:sc_home))} a", count: 0
  end

  test 'show has the record, roster with captain and player links' do
    get season_team_path(seasons(:fall), teams(:alpha))

    assert_response :success
    assert_select 'h1', text: teams(:alpha).name
    assert_select '.roster li', count: 2
    assert_select '.roster .captain-chip', count: 1
    assert_select ".roster a[href='#{season_player_path(seasons(:fall), players(:ada))}']"
  end

  test 'captain can see the team edit link' do
    get season_team_path(seasons(:fall), teams(:alpha))

    assert_select "a[href='#{edit_season_team_path(seasons(:fall), teams(:alpha))}']", text: 'Edit team'
  end

  test 'captain renames a team and uploads its logo globally' do
    logo = Rack::Test::UploadedFile.new(StringIO.new('png-bytes'), 'image/png', original_filename: 'logo.png')

    patch season_team_path(seasons(:fall), teams(:alpha)), params: { team: { name: 'New Alpha', logo: logo } }

    assert_redirected_to edit_season_team_path(seasons(:fall), teams(:alpha))
    assert_equal 'New Alpha', teams(:alpha).reload.name
    assert_predicate teams(:alpha).logo, :attached?
    assert_equal 'New Alpha', seasons(:spring).teams.find(teams(:alpha).id).name

    get season_team_path(seasons(:fall), teams(:alpha))

    assert_select "img[src='#{team_logo_path(teams(:alpha))}']"
  end

  test 'serves an uploaded team logo inline' do
    logo = Rack::Test::UploadedFile.new(StringIO.new('png-bytes'), 'image/png', original_filename: 'logo.png')
    teams(:alpha).logo.attach(logo)

    get team_logo_path(teams(:alpha))

    assert_response :success
    assert_equal 'image/png', response.media_type
    assert_equal 'png-bytes', response.body
  end

  test 'non-captain cannot edit a team' do
    sign_in_as(players(:grace))

    patch season_team_path(seasons(:fall), teams(:alpha)), params: { team: { name: 'Changed' } }

    assert_redirected_to root_path
    assert_equal 'Test Team Alpha', teams(:alpha).reload.name
  end

  test 'captain cannot edit another team' do
    patch season_team_path(seasons(:fall), teams(:bravo)), params: { team: { name: 'Changed' } }

    assert_redirected_to root_path
    assert_equal 'Test Team Bravo', teams(:bravo).reload.name
  end

  test 'captain cannot edit a team outside the selected season' do
    patch season_team_path(seasons(:scorecard), teams(:alpha)), params: { team: { name: 'Changed' } }

    assert_redirected_to root_path
    assert_equal 'Test Team Alpha', teams(:alpha).reload.name
  end

  test 'admin can edit any team' do
    sign_in_as(players(:zoe))

    patch season_team_path(seasons(:fall), teams(:bravo)), params: { team: { name: 'New Bravo' } }

    assert_redirected_to season_team_path(seasons(:fall), teams(:bravo))
    assert_equal 'New Bravo', teams(:bravo).reload.name
  end

  test 'duplicate team name renders the edit form with errors' do
    patch season_team_path(seasons(:fall), teams(:alpha)), params: { team: { name: teams(:bravo).name } }

    assert_response :unprocessable_content
    assert_select '.bg-red-50'
    assert_equal 'Test Team Alpha', teams(:alpha).reload.name
  end

  test 'show lists played and upcoming matches from the team perspective' do
    get season_team_path(seasons(:fall), teams(:bravo))

    assert_select "li##{dom_id(matches(:fall_alpha_bravo), :team)}", text: /1 - 2/ do
      assert_select 'a', text: teams(:alpha).name
      assert_select 'a[href=?]', match_path(matches(:fall_alpha_bravo)), text: 'Scorecard'
    end
    assert_select "li##{dom_id(matches(:fall_future), :team)}", text: /Scheduled/
  end

  test 'show marks a canceled night without a score or scorecard' do
    match_nights(:fall_upcoming).update!(canceled: true)

    get season_team_path(seasons(:fall), teams(:bravo))

    assert_select "li##{dom_id(matches(:fall_future), :team)}", text: /Canceled/
    assert_select "li##{dom_id(matches(:fall_future), :team)} a[href=?]", match_path(matches(:fall_future)), count: 0
  end

  test 'show says so when the team is not part of the season' do
    get season_team_path(seasons(:scorecard), teams(:alpha))

    assert_response :success
    assert_select 'p', text: "This team isn't part of this season."
  end

  test 'show is a 404 for an unknown team' do
    get season_team_path(seasons(:fall), 0)

    assert_response :not_found
  end

  test 'standings link team names to the team page' do
    get season_standings_path(seasons(:fall))

    assert_select "tr##{dom_id(teams(:alpha), :standings)} a[href='#{season_team_path(seasons(:fall), teams(:alpha))}']"
  end
end
