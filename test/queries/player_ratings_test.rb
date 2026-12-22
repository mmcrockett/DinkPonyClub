require 'test_helper'

class PlayerRatingsTest < ActiveSupport::TestCase
  setup do
    @season = seasons(:scorecard)
    @ada = players(:ada)
    @sam = players(:sam)
  end

  test 'a win between equal sides moves both partners by the same amount' do
    play(11, 9)

    ratings = PlayerRatings.new(@season)

    assert_in_delta 1512, ratings.for(@ada.id).elo
    assert_in_delta 1512, ratings.for(players(:grace).id).elo
    assert_in_delta 1488, ratings.for(@sam.id).elo
    assert_equal 1, ratings.for(@ada.id).games
  end

  test 'a lopsided score moves ratings more than a close one' do
    play(11, 0)

    assert_in_delta 1518, PlayerRatings.new(@season).for(@ada.id).elo
  end

  test 'an upset costs the favorite more than an expected win gains' do
    play(11, 9)
    play(9, 11, number: 2)

    assert_operator PlayerRatings.new(@season).for(@ada.id).elo, :<, 1500
  end

  test 'ratings are zero-sum across the four players' do
    play(11, 4)
    play(7, 11, number: 2)

    ratings = PlayerRatings.new(@season)

    assert_in_delta 6000, total(ratings)
  end

  test 'elo change records each game movement per player and nets to zero' do
    game = play(11, 9)
    ratings = PlayerRatings.new(@season)
    changes = [@ada, players(:grace), @sam, players(:ben)].map { |player| ratings.change_for(game.id, player.id) }

    assert_in_delta 12, changes.first.elo
    assert_equal changes.first, changes.second
    assert_in_delta(-12, changes.third.elo)
    assert_in_delta 0, changes.sum(&:elo)
  end

  test 'pupr change is the movement of the rounded pupr' do
    game = play(11, 9)
    ratings = PlayerRatings.new(@season)

    assert_in_delta 0.03, ratings.change_for(game.id, @ada.id).pupr
    assert_in_delta(-0.03, ratings.change_for(game.id, @sam.id).pupr)
  end

  test 'elo change is nil for a player who was not in the game' do
    game = play(11, 9)

    assert_nil PlayerRatings.new(@season).change_for(game.id, players(:ada).id + 9999)
  end

  test 'earlier seasons only see games up to their last match night' do
    play(11, 9)

    assert_equal 1, PlayerRatings.new(@season).for(@ada.id).games
    assert_equal 4, PlayerRatings.new(seasons(:fall)).for(@ada.id).games
  end

  test 'new players are seeded from their draft rank' do
    set_ranks('1', '4')
    Lineup.create!(match: matches(:fall_alpha_bravo), position: 4)

    ratings = PlayerRatings.new(seasons(:fall))

    assert_in_delta 6000, total(ratings)
    assert_operator ratings.for(@ada.id).elo, :>, ratings.for(@sam.id).elo
  end

  test 'new players without a rank are seeded from the line they first play' do
    Lineup.create!(match: matches(:fall_alpha_bravo), position: 4)

    ratings = PlayerRatings.new(seasons(:fall))

    assert_in_delta 7020, total(ratings)
  end

  test 'rostered players without games show their seed and no rated games' do
    Lineup.create!(match: matches(:fall_alpha_bravo), position: 4)
    ranked = roster('Ranked', '2B')
    unranked = roster('Unranked', nil)

    ratings = PlayerRatings.new(seasons(:fall))

    assert_in_delta 1585, ratings.for(ranked.id).elo
    assert_equal 0, ratings.for(ranked.id).games
    assert_nil ratings.for(unranked.id)
  end

  test 'pupr maps 1500 to 3.5 and 400 points to one rating point' do
    assert_in_delta 3.5, PlayerRatings::Rating.new(1500.0, 0).pupr
    assert_in_delta 4.5, PlayerRatings::Rating.new(1900.0, 0).pupr
    assert_in_delta 2.0, PlayerRatings::Rating.new(0.0, 0).pupr
  end

  test 'a second instance reuses the cached replay instead of reading games again' do
    play(11, 9)
    PlayerRatings.new(@season).for(@ada.id)

    queries = capture_sql { PlayerRatings.new(@season).for(@ada.id) }

    assert_equal(1, queries.count { |sql| sql.match?(/COUNT\(\*\) FROM .games./) })
    assert_empty queries.grep(/JOIN .matches./)
  end

  test 'a new game invalidates the cached replay' do
    play(11, 9)
    PlayerRatings.new(@season).for(@ada.id)
    play(11, 9, number: 2)

    assert_equal 2, PlayerRatings.new(@season).for(@ada.id).games
  end

  test 'changing K recalculates existing games and uses a new cached replay' do
    play(11, 9)

    assert_in_delta 1512, PlayerRatings.new(@season).for(@ada.id).elo

    EloSetting.current.update!(k_factor: 12)

    assert_in_delta 1506, PlayerRatings.new(@season).for(@ada.id).elo
  end

  test 'dynamic K tapers from the selected value to half after 40 average prior games' do
    games = Array.new(42) do |index|
      lineup = Lineup.find_or_create_by!(match: matches(:scorecard_match), position: (index / 3) + 1)
      Game.create!(lineup: lineup, number: (index % 3) + 1,
                   home_score: index.even? ? 11 : 9, away_score: index.even? ? 9 : 11,
                   home_player_a: @ada, home_player_b: players(:grace),
                   away_player_a: @sam, away_player_b: players(:ben))
    end
    ratings = PlayerRatings.new(@season, k_factor: 24, dynamic: true)
    home_advantage = 0.0
    factors = games.map do |game|
      expected = 1 / (1 + (10**(-home_advantage / 400.0)))
      delta = ratings.change_for(game.id, @ada.id).elo
      home_advantage += 2 * delta
      delta / ((game.home_score > game.away_score ? 1.0 : 0.0) - expected)
    end

    assert_in_delta 24, factors[0]
    assert_in_delta 23.7, factors[1]
    assert_in_delta 12.3, factors[39]
    assert_in_delta 12, factors[40]
    assert_in_delta 12, factors[41]
  end

  test 'dynamic K uses average experience and keeps player changes zero-sum' do
    play(11, 9)
    play(9, 11, number: 2)
    game = play(11, 9, number: 3)
    game.update!(away_player_b: players(:zoe))
    ratings = PlayerRatings.new(@season, k_factor: 24, dynamic: true)
    ids = [@ada.id, players(:grace).id, @sam.id, players(:zoe).id]
    changes = ids.map { |id| ratings.change_for(game.id, id).elo }
    before = ids.zip(changes).map { |id, change| ratings.for(id).elo - change }
    expected = 1 / (1 + (10**(((before[2] + before[3] - before[0] - before[1]) / 2) / 400.0)))

    assert_in_delta 23.55, changes.first / (1 - expected)
    assert_in_delta changes.first, changes.second
    assert_in_delta(-changes.first, changes.third)
    assert_in_delta 0, changes.sum
  end

  test 'switching dynamic mode recalculates existing games without reusing the fixed cache' do
    play(11, 9)
    play(11, 9, number: 2)
    fixed = PlayerRatings.new(@season).for(@ada.id).elo

    EloSetting.current.update!(dynamic: true)
    dynamic = PlayerRatings.new(@season).for(@ada.id).elo

    assert_operator dynamic, :<, fixed
    EloSetting.current.update!(dynamic: false)

    assert_in_delta fixed, PlayerRatings.new(@season).for(@ada.id).elo
  end

  test 'a changed draft rank invalidates the cached replay' do
    Lineup.create!(match: matches(:fall_alpha_bravo), position: 4)
    ranked = roster('Ranked', '2B')
    PlayerRatings.new(seasons(:fall)).for(ranked.id)
    RosterSpot.find_by!(season: seasons(:fall), player: ranked).update!(draft_rank: '1')

    assert_in_delta 1755, PlayerRatings.new(Season.find(seasons(:fall).id)).for(ranked.id).elo
  end

  private

  def capture_sql(&)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] }
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record', &)
    queries
  end

  def total(ratings)
    [@ada, players(:grace), @sam, players(:ben)].sum { |player| ratings.for(player.id).elo }
  end

  def play(home_score, away_score, number: 1)
    lineup = Lineup.find_or_create_by!(match: matches(:scorecard_match), position: 1)
    Game.create!(lineup: lineup, number: number, home_score: home_score, away_score: away_score,
                 home_player_a: @ada, home_player_b: players(:grace), away_player_a: @sam, away_player_b: players(:ben))
  end

  def set_ranks(home_rank, away_rank)
    %i[ada grace].each { |name| roster_spot(name).update!(draft_rank: home_rank) }
    %i[sam ben].each { |name| roster_spot(name).update!(draft_rank: away_rank) }
  end

  def roster_spot(name)
    RosterSpot.find_by!(season: seasons(:fall), player: players(name))
  end

  def roster(first_name, rank)
    player = Player.create!(first_name: first_name, last_name: 'Test')
    RosterSpot.create!(season: seasons(:fall), team: teams(:alpha), player: player, draft_rank: rank)
    player
  end
end
