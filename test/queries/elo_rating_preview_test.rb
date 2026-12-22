require 'test_helper'

class EloRatingPreviewTest < ActiveSupport::TestCase
  setup do
    @season = seasons(:fall)
  end

  test 'selects the most recent season with games rather than an empty newer season' do
    Season.create!(name: 'Future', starts_on: @season.starts_on + 1.year, lines_per_match: 4)

    assert_equal @season, EloRatingPreview.latest_season
  end

  test 'returns no season when there are no games' do
    Game.delete_all

    assert_nil EloRatingPreview.latest_season
  end

  test 'includes all active participants when there are fewer than twenty' do
    players(:sam).update!(status: :inactive)
    RosterSpot.create!(season: @season, team: teams(:alpha), player: players(:zoe))
    rows = EloRatingPreview.new(@season).rows

    assert_equal [players(:ada).id, players(:ben).id, players(:grace).id].sort, rows.map { |row| row.player.id }.sort
  end

  test 'does not omit anyone when there are exactly twenty participants' do
    add_players_with_games(16)

    assert_equal 20, EloRatingPreview.new(@season).rows.size
  end

  test 'samples uneven deciles without duplicates' do
    add_players_with_games(20)
    [players(:ada), players(:grace), players(:sam)].each { |player| player.update!(status: :inactive) }
    selected = EloRatingPreview.new(@season).rows.map { |row| row.player.id }

    assert_equal 20, selected.size
    assert_equal 20, selected.uniq.size
  end

  test 'selects two players from each decile throughout the rating range' do
    add_players_with_games(40)
    ratings = PlayerRatings.new(@season)
    ranked = PlayerStats.new(@season, ratings:).rows
                        .select { |row| row.player.active? && row.games.positive? }
                        .sort_by { |row| [-ratings.for(row.player.id).elo, row.player.full_name, row.player.id] }
    selected = EloRatingPreview.new(@season).rows.map { |row| row.player.id }
    expected = 10.times.flat_map do |decile|
      group = ranked[(decile * ranked.size / 10)...((decile + 1) * ranked.size / 10)]
      [group[group.size / 4].player.id, group[3 * group.size / 4].player.id]
    end

    assert_equal 20, selected.size
    assert_equal selected.size, selected.uniq.size
    assert_equal expected, selected
  end

  private

  def add_players_with_games(count)
    count.times.each_slice(4).with_index do |indexes, index|
      group = indexes.map { |number| Player.create!(first_name: 'Sample', last_name: "Player#{number}") }
      lineup = Lineup.create!(match: matches(:fall_alpha_bravo), position: index + 2)
      Game.create!(lineup: lineup, number: 1, home_score: 11, away_score: 9,
                   home_player_a: group[0], home_player_b: group[1],
                   away_player_a: group[2], away_player_b: group[3])
    end
  end
end
