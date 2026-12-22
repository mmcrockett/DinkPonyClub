# frozen_string_literal: true

class Team < ApplicationRecord
  LOGO_TYPES = %w[image/png image/jpeg image/webp].freeze
  MAX_LOGO_BYTES = 1.megabyte

  has_many :roster_spots, dependent: :destroy
  has_many :players, through: :roster_spots
  has_many :seasons, -> { distinct }, through: :roster_spots
  has_many :home_matches, class_name: 'Match', foreign_key: :home_team_id, dependent: :destroy,
                          inverse_of: :home_team
  has_many :away_matches, class_name: 'Match', foreign_key: :away_team_id, dependent: :destroy,
                          inverse_of: :away_team

  has_one_attached :logo

  validates :name, presence: true, uniqueness: true

  validate :logo_is_small_image
  before_validation :set_logo_key, on: :create

  def roster_for(season)
    Player.joins(:roster_spots)
          .where(roster_spots: { team_id: id, season_id: season.id })
          .by_name
  end

  def matches_in(season)
    Match.where(season: season).where(home_team: self).or(Match.where(season: season).where(away_team: self))
  end

  private

  def logo_is_small_image
    return unless logo.attached?

    errors.add(:logo, :invalid) unless LOGO_TYPES.include?(logo.blob.content_type)
    errors.add(:logo, :too_big) if logo.blob.byte_size > MAX_LOGO_BYTES
  end

  def set_logo_key
    self.logo_key ||= name.to_s.parameterize
  end
end
