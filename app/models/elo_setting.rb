# frozen_string_literal: true

class EloSetting < ApplicationRecord
  DEFAULT_K_FACTOR = 24
  MIN_K_FACTOR = 5
  MAX_K_FACTOR = 30

  validates :k_factor, numericality: { only_integer: true, in: MIN_K_FACTOR..MAX_K_FACTOR }

  def self.current
    find_or_create_by!(id: 1) { |setting| setting.k_factor = DEFAULT_K_FACTOR }
  end
end
