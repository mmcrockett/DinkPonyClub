# frozen_string_literal: true

class EloSetting < ApplicationRecord
  DEFAULT_K_FACTOR = 24
  MIN_K_FACTOR = 5
  MAX_K_FACTOR = 30
  DYNAMIC_VALUES = [true, false, 1, 0, '1', '0'].freeze

  validates :k_factor, numericality: { only_integer: true, in: MIN_K_FACTOR..MAX_K_FACTOR }
  validate :dynamic_value

  def self.current
    find_or_create_by!(id: 1) { |setting| setting.k_factor = DEFAULT_K_FACTOR }
  end

  private

  def dynamic_value
    errors.add(:dynamic, :inclusion) unless DYNAMIC_VALUES.any? { |value| value.eql?(dynamic_before_type_cast) }
  end
end
