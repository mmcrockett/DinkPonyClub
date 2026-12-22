# frozen_string_literal: true

class PlayerRatings
  module DynamicK
    DYNAMIC_FULL_EXPERIENCE = 40.0
    DYNAMIC_MIN_FRACTION = 0.5

    private

    def configure_k(k_factor, dynamic)
      setting = EloSetting.current if k_factor.nil? || dynamic.nil?
      @k_factor = k_factor || setting.k_factor
      @dynamic = dynamic.nil? ? setting.dynamic : dynamic
    end

    def effective_k(players)
      return @k_factor unless @dynamic

      experience = players.sum(&:games) / players.size.to_f
      progress = [experience / DYNAMIC_FULL_EXPERIENCE, 1.0].min
      @k_factor * (1 - ((1 - DYNAMIC_MIN_FRACTION) * progress))
    end
  end
end
