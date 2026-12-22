# frozen_string_literal: true

class EloRatingPreview
  DECILES = 10
  SAMPLE_SIZE = 20

  def self.latest_season
    Season.joins(matches: { lineups: :games }).distinct.order(starts_on: :desc, id: :desc).first
  end

  def initialize(season)
    @season = season
  end

  def rows
    ratings = PlayerRatings.new(@season)
    ranked = ranked_players(ratings)
    return ranked if ranked.size <= SAMPLE_SIZE

    (0...DECILES).flat_map { |decile| sample_decile(ranked, decile) }
  end

  private

  def ranked_players(ratings)
    PlayerStats.new(@season, ratings:).rows
               .select { |row| eligible?(row) }
               .sort_by { |row| [-ratings.for(row.player.id).elo, row.player.full_name, row.player.id] }
  end

  def eligible?(row)
    row.player.active? && row.games.positive? && row.rated_games.to_i.positive?
  end

  def sample_decile(ranked, decile)
    start = decile * ranked.size / DECILES
    finish = (decile + 1) * ranked.size / DECILES
    group = ranked[start...finish]
    [group[group.size / 4], group[3 * group.size / 4]]
  end
end
