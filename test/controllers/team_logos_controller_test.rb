require 'test_helper'

class TeamLogosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @team = teams(:alpha)
    @season = seasons(:fall)
  end

  test 'the captain can upload and replace a team logo' do
    sign_in_as players(:ada)
    get season_team_path(@season, @team)

    assert_select 'summary', text: 'Edit team logo'

    patch_logo(valid_logo)
    original_blob_id = @team.reload.logo.blob_id
    patch_logo(valid_logo)

    assert_redirected_to season_team_path(@season, @team)
    assert_not_equal original_blob_id, @team.reload.logo.blob_id

    follow_redirect!

    assert_select 'img[src^=?]', team_logo_path(@team)

    get team_logo_path(@team)

    assert_equal 'image/webp', response.media_type
  end

  test 'a captain cannot update another team logo' do
    sign_in_as players(:ada)
    @team = teams(:bravo)

    get season_team_path(@season, @team)

    assert_select 'summary', text: 'Edit team logo', count: 0

    patch_logo(valid_logo)

    assert_response :forbidden
    assert_not @team.reload.logo.attached?
  end

  test 'a captain cannot use a past season to update the shared logo' do
    sign_in_as players(:ada)
    @season = seasons(:spring)

    patch_logo(valid_logo)

    assert_response :forbidden
    assert_not @team.reload.logo.attached?
  end

  test 'a rostered player without captain permission cannot update the logo' do
    sign_in_as players(:grace)

    patch_logo(valid_logo)

    assert_response :forbidden
    assert_not @team.reload.logo.attached?
  end

  test 'an administrator can update another team logo' do
    sign_in_as players(:zoe)
    @team = teams(:bravo)

    patch_logo(valid_logo)

    assert_redirected_to season_team_path(@season, @team)
    assert_predicate @team.reload.logo, :attached?
  end

  test 'a file with a misleading image filename leaves the existing logo in place' do
    sign_in_as players(:ada)
    patch_logo(valid_logo)
    original_blob_id = @team.reload.logo.blob_id
    fake_image = Rack::Test::UploadedFile.new(StringIO.new('plain text'), 'image/png', original_filename: 'fake.png')

    patch_logo(fake_image)

    assert_redirected_to season_team_path(@season, @team)
    assert_equal original_blob_id, @team.reload.logo.blob_id
    assert_equal 'Choose a PNG, JPEG or WebP image up to 1 MB.', flash[:alert]
  end

  test 'a signed-out user cannot update the logo' do
    patch_logo(valid_logo)

    assert_redirected_to root_path
    assert_not @team.reload.logo.attached?
  end

  private

  def patch_logo(upload)
    patch season_team_logo_path(@season, @team), params: { team: { logo: upload } }
  end

  def valid_logo
    path = Rails.root.join('app/assets/images/team-logos/net-gainz.webp')
    Rack::Test::UploadedFile.new(path.to_s, 'image/webp')
  end
end
