# frozen_string_literal: true

module Admin
  class EloSettingsController < ApplicationController
    include SeasonScoped

    PREVIEW_LIMIT = 10

    before_action :require_admin
    before_action :set_elo_setting

    def show
      prepare_preview
    end

    def update
      if @elo_setting.update(elo_setting_params)
        redirect_to admin_elo_setting_path, notice: t('.saved')
      else
        prepare_preview
        render :show, status: :unprocessable_content
      end
    end

    def preview
      @season = current_season
      setting = EloSetting.new(k_factor: params.expect(:k_factor))

      if setting.invalid?
        render json: { errors: setting.errors.full_messages }, status: :unprocessable_content
      elsif @season
        render_elo_preview(setting)
      else
        render json: {}
      end
    end

    private

    def set_elo_setting
      @elo_setting = EloSetting.current
    end

    def elo_setting_params
      params.expect(elo_setting: %i[k_factor])
    end

    def prepare_preview
      @season = current_season
      @preview_rows = preview_rows if @season
    end

    def preview_rows
      ratings = PlayerRatings.new(@season)
      PlayerStats.new(@season, ratings:).rows
                 .select { |row| row.rated_games.to_i.positive? }
                 .sort_by { |row| [-row.rating, row.player.full_name] }
                 .first(PREVIEW_LIMIT)
    end

    def render_elo_preview(setting)
      ratings = PlayerRatings.new(@season, k_factor: setting.k_factor)
      render json: preview_rows.to_h { |row| [row.player.id, ratings.for(row.player.id).elo.round] }
    end
  end
end
