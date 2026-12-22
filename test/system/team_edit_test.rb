require 'application_system_test_case'

class TeamEditSystemTest < ApplicationSystemTestCase
  test 'selecting a logo uploads it without losing an unfinished name edit' do
    team = teams(:alpha)
    sign_in_as players(:ada), return_to: edit_season_team_path(seasons(:fall), team)
    fill_in 'Name', with: 'Unfinished name'

    attach_file 'Logo', Rails.root.join('app/assets/images/team-logos/big-dink-energy.webp')

    assert_text 'Team details updated.'
    assert_selector "img[src='#{team_logo_path(team)}']"
    assert_field 'Name', with: 'Unfinished name'
    assert_equal 'Test Team Alpha', team.reload.name
  end

  test 'invalid logo shows an error without losing an unfinished name edit' do
    sign_in_as players(:ada), return_to: edit_season_team_path(seasons(:fall), teams(:alpha))
    fill_in 'Name', with: 'Unfinished name'

    attach_file 'Logo', Rails.public_path.join('icon.png')

    assert_text 'Logo must be 1 MB or smaller'
    assert_field 'Name', with: 'Unfinished name'
    assert_not teams(:alpha).reload.logo.attached?
  end
end
