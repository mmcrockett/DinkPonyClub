require 'test_helper'

class TeamTest < ActiveSupport::TestCase
  test 'valid fixture' do
    assert_predicate teams(:alpha), :valid?
  end

  test 'requires a unique name' do
    team = Team.new(name: teams(:alpha).name)

    assert_not team.valid?
    assert_includes team.errors[:name], 'has already been taken'
  end

  test 'accepts a small supported image as its logo' do
    teams(:alpha).logo.attach(uploaded_logo('image/png', 'logo.png', 'png-bytes'))

    assert_predicate teams(:alpha), :valid?
  end

  test 'rejects unsupported and oversized logos' do
    unsupported = Team.new(name: 'Unsupported Logo')
    unsupported.logo.attach(uploaded_logo('text/plain', 'logo.txt', 'text'))
    oversized = Team.new(name: 'Oversized Logo')
    oversized.logo.attach(uploaded_logo('image/png', 'logo.png', 'x' * (Team::MAX_LOGO_BYTES + 1)))

    assert_not unsupported.valid?
    assert_not oversized.valid?
    assert_includes unsupported.errors[:logo], 'must be a PNG, JPEG or WebP image'
    assert_includes oversized.errors[:logo], 'must be 1 MB or smaller'
  end

  test 'persists across seasons' do
    assert_includes teams(:alpha).seasons, seasons(:fall)
    assert_includes teams(:alpha).seasons, seasons(:spring)
  end

  test 'roster_for returns only that season players, sorted by name' do
    roster = teams(:alpha).roster_for(seasons(:fall))

    assert_equal [players(:ada), players(:grace)], roster.to_a
  end

  test 'destroying a team destroys its roster spots' do
    assert_difference('RosterSpot.count', -2) do
      teams(:bravo).destroy
    end
  end

  private

  def uploaded_logo(content_type, filename, content)
    Rack::Test::UploadedFile.new(StringIO.new(content), content_type, original_filename: filename)
  end
end
